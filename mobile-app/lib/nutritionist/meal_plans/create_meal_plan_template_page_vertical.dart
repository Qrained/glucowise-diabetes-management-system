import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import '../../config/api.dart';
import '../../widgets/custom_dialogs.dart';
import '../../widgets/ios_back_button.dart';
import '../../services/api_service.dart';
import '../../services/csv_import_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';

class CreateMealPlanTemplatePageVertical extends StatefulWidget {
  final int nutritionistId;
  final Map<String, dynamic>? template;

  const CreateMealPlanTemplatePageVertical({
    super.key,
    required this.nutritionistId,
    this.template,
  });

  @override
  State<CreateMealPlanTemplatePageVertical> createState() =>
      _CreateMealPlanTemplatePageVerticalState();
}

class _CreateMealPlanTemplatePageVerticalState
    extends State<CreateMealPlanTemplatePageVertical> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _nutritionistNoteController = TextEditingController();
  final _scrollController = ScrollController();

  bool _isLoading = false;
  bool _isLoadingData = false;
  List<Map<String, dynamic>> _patients = [];
  int? _selectedPatientId;
  Map<String, dynamic>? _selectedPatient;

  // Meal plan entries
  final Map<int, Map<String, Map<String, dynamic>>> _mealEntries = {};

  static const List<String> _mealTypes = [
    'Breakfast',
    'Snack',
    'Lunch',
    'Dinner',
    'Dessert',
  ];

  static const List<String> _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  // Patient data (nutritional goals only - weight comes from API)
  Map<String, dynamic> _patientGoals = {
    'calorie_goal': 2000,
    'carb_goal': 250,
    'protein_goal': 120,
    'fat_goal': 60,
  };
  bool _loadingPatientData = false;

  @override
  void initState() {
    super.initState();
    if (widget.template != null) {
      _loadTemplateData();
    }
    _loadPatients();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _nutritionistNoteController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadTemplateData() async {
    setState(() {
      _isLoadingData = true;
    });

    try {
      _nameController.text = widget.template!['name'] ?? '';
      _descriptionController.text = widget.template!['description'] ?? '';
      _selectedPatientId = widget.template!['assigned_patient_id'];
      _nutritionistNoteController.text =
          widget.template!['nutritionist_note'] ?? '';

      // Load meal entries
      if (widget.template!['entries'] != null) {
        final entries = widget.template!['entries'] as List;
        _mealEntries.clear();
        for (var entry in entries) {
          final dayNumber = entry['day_number'] as int;
          final mealType = entry['meal_type'] as String;
          if (!_mealEntries.containsKey(dayNumber)) {
            _mealEntries[dayNumber] = {};
          }
          _mealEntries[dayNumber]![mealType] = {
            'description': entry['meal_description'] ?? '',
            'calories': entry['calories'],
          };
        }
      }
    } catch (e) {
      debugPrint('Error loading template data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
        if (_selectedPatientId != null) {
          _loadPatientData(_selectedPatientId!);
        }
      }
    }
  }

  Future<void> _loadPatients() async {
    try {
      final patients = await ApiService.getNutritionistPatients(
        widget.nutritionistId,
        filter: 'approved',
      );
      if (mounted) {
        setState(() {
          _patients = patients;
        });
        
        // Debug logging
        if (patients.isNotEmpty) {
          debugPrint('====== LOADED PATIENTS ======');
          debugPrint('Total patients: ${patients.length}');
          final firstPatient = patients.first;
          debugPrint('Sample patient data: ${firstPatient.toString()}');
          debugPrint('Has age? ${firstPatient.containsKey('age')}');
          debugPrint('Age value: ${firstPatient['age']}');
          debugPrint('Has gender? ${firstPatient.containsKey('gender')}');
          debugPrint('Gender value: ${firstPatient['gender']}');
          debugPrint('Has healthGoal? ${firstPatient.containsKey('healthGoal')}');
          debugPrint('Health Goal value: ${firstPatient['healthGoal']}');
          debugPrint('Has currentWeight? ${firstPatient.containsKey('currentWeight')}');
          debugPrint('Current Weight value: ${firstPatient['currentWeight']}');
          debugPrint('Has targetWeight? ${firstPatient.containsKey('targetWeight')}');
          debugPrint('Target Weight value: ${firstPatient['targetWeight']}');
          debugPrint('Has height? ${firstPatient.containsKey('height')}');
          debugPrint('Height value: ${firstPatient['height']}');
          debugPrint('===========================');
        }
        
        if (_selectedPatientId != null) {
          _selectedPatient = _patients.firstWhere(
            (p) => p['id'] == _selectedPatientId,
            orElse: () => {},
          );
          _loadPatientData(_selectedPatientId!);
        }
      }
    } catch (e) {
      debugPrint('Error loading patients: $e');
    }
  }

  Future<void> _loadPatientData(int patientId) async {
    setState(() {
      _loadingPatientData = true;
    });

    try {
      // Load patient goals from SharedPreferences (for nutritional goals only)
      final prefs = await SharedPreferences.getInstance();
      final calorieGoal = prefs.getDouble('patient_${patientId}_calorie_goal');
      final carbGoal = prefs.getDouble('patient_${patientId}_carb_goal');
      final proteinGoal = prefs.getDouble('patient_${patientId}_protein_goal');
      final fatGoal = prefs.getDouble('patient_${patientId}_fat_goal');

      if (mounted) {
        setState(() {
          _patientGoals = {
            'calorie_goal': calorieGoal ?? 2000,
            'carb_goal': carbGoal ?? 250,
            'protein_goal': proteinGoal ?? 120,
            'fat_goal': fatGoal ?? 60,
            // Note: weight_goal and current_weight now come from API response
          };
          _loadingPatientData = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading patient data: $e');
      if (mounted) {
        setState(() {
          _loadingPatientData = false;
        });
      }
    }
  }

  void _showPatientPicker() {
    if (_patients.isEmpty) {
      CustomDialogs.showInfoSnackBar(context, 'No patients available');
      return;
    }

    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Select Patient'),
        actions: [
          ..._patients.map((patient) {
            final isSelected = _selectedPatientId == patient['id'];
            return CupertinoActionSheetAction(
              onPressed: () {
                final patientId = patient['id'] as int?;
                setState(() {
                  _selectedPatientId = patientId;
                  _selectedPatient = patient;
                });
                if (patientId != null) {
                  _loadPatientData(patientId);
                }
                Navigator.pop(context);
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      patient['name'] ?? patient['full_name'] ?? 'Unknown',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      CupertinoIcons.checkmark,
                      color: Color(0xFF007AFF),
                      size: 18,
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  int _calculateDayCalories(int dayNumber) {
    int total = 0;
    if (_mealEntries.containsKey(dayNumber)) {
      for (var mealType in _mealTypes) {
        final entry = _mealEntries[dayNumber]![mealType];
        if (entry != null && entry['calories'] != null) {
          total += entry['calories'] as int;
        }
      }
    }
    return total;
  }

  void _copyDayMeals(int fromDay, int toDay) {
    if (_mealEntries.containsKey(fromDay)) {
      setState(() {
        _mealEntries[toDay] = Map.from(_mealEntries[fromDay]!.map(
          (key, value) => MapEntry(key, Map<String, dynamic>.from(value)),
        ));
      });
      CustomDialogs.showSuccessSnackBar(
        context,
        'Copied ${_dayNames[fromDay - 1]} meals to ${_dayNames[toDay - 1]}',
      );
    }
  }

  Future<void> _saveTemplate() async {
    if (_nameController.text.trim().isEmpty) {
      CustomDialogs.showErrorSnackBar(context, 'Please enter a template name');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      const duration = 7;

      final uri = widget.template != null
          ? Uri.parse(
              '${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates/${widget.template!['id']}',
            )
          : Uri.parse(
              '${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates',
            );

      final List<Map<String, dynamic>> entries = [];
      for (int day = 1; day <= duration; day++) {
        if (_mealEntries.containsKey(day)) {
          for (var mealType in _mealTypes) {
            if (_mealEntries[day]!.containsKey(mealType)) {
              final meal = _mealEntries[day]![mealType]!;
              if ((meal['description'] as String? ?? '').trim().isNotEmpty) {
                entries.add({
                  'day_number': day,
                  'meal_type': mealType,
                  'meal_description': meal['description'] ?? '',
                  'calories': meal['calories'],
                });
              }
            }
          }
        }
      }

      final body = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'duration_days': duration,
        'target_calories': 0,
        'target_carbs': 0,
        'target_protein': 0,
        'target_fat': 0,
        'nutritionist_note': _nutritionistNoteController.text.trim(),
        'entries': entries,
        if (_selectedPatientId != null)
          'assigned_patient_id': _selectedPatientId,
      };

      final response = widget.template != null
          ? await http.put(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: json.encode(body),
            )
          : await http.post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: json.encode(body),
            );

      if (mounted) {
        if (response.statusCode == 200 || response.statusCode == 201) {
          CustomDialogs.showSuccessSnackBar(
            context,
            widget.template != null
                ? 'Template updated successfully!'
                : 'Template created successfully!',
          );
          Navigator.of(context).pop(true);
        } else {
          final errorBody = json.decode(response.body);
          CustomDialogs.showErrorSnackBar(
            context,
            errorBody['error'] ?? 'Failed to save template',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error saving template: ${e.toString()}',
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

  // CSV Import Methods
  Future<void> _importFromCsv() async {
    try{
      print('═══════════════════════════════════════');
      print('📥 CSV IMPORT: Starting...');
      print('═══════════════════════════════════════');

      // Pick CSV file only
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        print('❌ User cancelled file selection');
        return; // User cancelled
      }

      final file = result.files.first;
      
      print('✅ File selected:');
      print('  Name: ${file.name}');
      print('  Extension: ${file.extension}');
      print('  Size: ${file.size} bytes');
      print('  Path: ${file.path ?? "null"}');
      print('  Has bytes: ${file.bytes != null}');
      
      if (file.bytes == null) {
        print('❌ ERROR: No bytes available!');
        if (mounted) {
          CustomDialogs.showErrorSnackBar(
            context,
            'Could not read file. Please ensure the file is accessible.',
          );
        }
        return;
      }

      print('📦 Bytes available: ${file.bytes!.length}');

      // Show loading
      setState(() {
        _isLoading = true;
      });

      try {
        // Import CSV file
        print('🔄 Calling CsvImportService...');
        final importedData = await CsvImportService.importMealPlan(file.bytes!);

        print('✅ Import successful! Days imported: ${importedData.keys.length}');

        // Validate data
        final validation = CsvImportService.validateImportedData(importedData);
        print('📊 Validation results:');
        print('  Total meals: ${validation['totalMeals']}');
        print('  Meals with calories: ${validation['mealsWithCalories']}');
        print('  Warnings: ${(validation['warnings'] as List).length}');
        print('  Errors: ${(validation['errors'] as List).length}');

        if (!validation['isValid']) {
          if (mounted) {
            _showImportErrors(validation);
          }
          print('═══════════════════════════════════════\n');
          return;
        }

        // Show preview dialog
        if (!mounted) return;
        final confirmed = await _showImportPreview(importedData, validation);

        if (confirmed == true && mounted) {
          setState(() {
            _mealEntries.clear();
            _mealEntries.addAll(importedData);
          });

          CustomDialogs.showSuccessSnackBar(
            context,
            'Imported ${validation['totalMeals']} meals successfully!',
          );
          print('✅ Import completed and applied!');
        } else {
          print('❌ User cancelled import after preview');
        }
      } catch (e, stackTrace) {
        print('❌ Import error: ${e.toString()}');
        print('Stack trace: $stackTrace');
        if (mounted) {
          CustomDialogs.showErrorSnackBar(
            context,
            'Error importing CSV file: ${e.toString()}',
          );
        }
      }
      
      print('═══════════════════════════════════════\n');
    } catch (e) {
      print('❌ File picker error: ${e.toString()}');
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error selecting file: ${e.toString()}',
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

  Future<bool?> _showImportPreview(
    Map<int, Map<String, Map<String, dynamic>>> importedData,
    Map<String, dynamic> validation,
  ) async {
    return showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Import Preview'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Text(
              '✅ Found ${validation['totalMeals']} meals',
              style: const TextStyle(fontSize: 14),
            ),
            Text(
              '📊 ${validation['mealsWithCalories']} meals with calories',
              style: const TextStyle(fontSize: 14),
            ),
            if ((validation['warnings'] as List).isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                '⚠️ Warnings:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              ...(validation['warnings'] as List).take(3).map((warning) =>
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $warning',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              if ((validation['warnings'] as List).length > 3)
                Text(
                  '... and ${(validation['warnings'] as List).length - 3} more',
                  style: const TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Import this data?',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  void _showImportErrors(Map<String, dynamic> validation) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Import Errors'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const Text(
              'The following errors were found:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),
            ...(validation['errors'] as List).take(5).map((error) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $error',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            if ((validation['errors'] as List).length > 5)
              Text(
                '... and ${(validation['errors'] as List).length - 5} more errors',
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
          ],
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // NEW: Download CSV template (RECOMMENDED) - Using Share Dialog
  Future<void> _downloadCsvTemplate() async {
    try {
      // Create CSV template string
      final csvContent = CsvImportService.createSampleTemplate();

      // Save to TEMPORARY directory (accessible for sharing)
      final tempDir = await getTemporaryDirectory();
      final filePath = '${tempDir.path}/Meal_Plan_Template.csv';
      
      final file = File(filePath);
      await file.writeAsString(csvContent);

      // SHARE the file (user can save it anywhere they want!)
      final xFile = XFile(filePath);
      await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          subject: 'Meal Plan Template - GlucoWise',
          text: '📋 Meal Plan Template\n\n'
                '1. Save this CSV file to your device\n'
                '2. Open with Google Sheets or any spreadsheet app\n'
                '3. Fill in your meal plan data\n'
                '4. Import back into GlucoWise app',
        ),
      );

      // Show success message
      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Template ready! Choose where to save it.',
        );
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error sharing template: ${e.toString()}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7), // iOS system background
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: Text(
          widget.template != null ? 'Edit Meal Plan' : 'Create Meal Plan',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w500, // Medium weight
            color: Color(0xFF1C1C1E),
            fontFamily: '.SF Pro Text',
          ),
        ),
        centerTitle: true,
        actions: [
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.only(right: 16),
                child: CupertinoActivityIndicator(),
              ),
            )
          else
            CupertinoButton(
              padding: const EdgeInsets.only(right: 16),
              onPressed: _saveTemplate,
              child: const Text(
                'Save',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w400, // Blue text, not button
                  color: Color(0xFF007AFF),
                ),
              ),
            ),
        ],
      ),
      body: _isLoadingData
          ? const Center(child: CupertinoActivityIndicator())
          : CustomScrollView(
              controller: _scrollController,
              slivers: [
                // Template Details Section - grouped in one card
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  CupertinoIcons.doc_text_fill,
                                  color: Color(0xFF007AFF),
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Text(
                                'Template Details',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1C1C1E),
                                  fontFamily: '.SF Pro Text',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          _buildTextField(
                            controller: _nameController,
                            placeholder: 'e.g., DEWI - Week 1 - Low GI',
                            label: 'Template Name',
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            controller: _descriptionController,
                            placeholder: 'Brief description...',
                            label: 'Description',
                            maxLines: 13,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            controller: _nutritionistNoteController,
                            placeholder: 'Note to patient...',
                            label: 'Note to Patient',
                            maxLines: 13,
                          ),
                          const SizedBox(height: 16),
                          _buildPatientSelector(),
                        ],
                      ),
                    ),
                  ),
                ),

                // Quick Import Section - utility card
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9FB),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFE5E5EA),
                        width: 1,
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
                                color: const Color(0xFF8E8E93).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                CupertinoIcons.arrow_down_doc,
                                color: Color(0xFF8E8E93),
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Quick Import',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1C1C1E),
                                fontFamily: '.SF Pro Text',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Padding(
                          padding: EdgeInsets.only(left: 32),
                          child: Text(
                            'Import meal plan from CSV file',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: _importFromCsv,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF007AFF),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        CupertinoIcons.arrow_down_doc,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Import File',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: GestureDetector(
                                onTap: _downloadCsvTemplate,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFE5E5EA),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        CupertinoIcons.arrow_down_circle,
                                        color: Color(0xFF8E8E93),
                                        size: 16,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Get Template',
                                        style: TextStyle(
                                          color: Color(0xFF8E8E93),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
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

                // Patient Reference Panel (if patient selected)
                if (_selectedPatientId != null && _selectedPatient != null)
                  SliverToBoxAdapter(
                    child: _buildPatientReferencePanel(),
                  ),

                // Day Cards
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final dayNumber = index + 1;
                      return _buildDayCard(dayNumber);
                    },
                    childCount: 7,
                  ),
                ),

                // Bottom padding
                const SliverToBoxAdapter(
                  child: SizedBox(height: 60),
                ),
              ],
            ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String placeholder,
    required String label,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Color(0xFF8E8E93),
            fontFamily: '.SF Pro Text',
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF9F9FB), // Lighter input bg
            borderRadius: BorderRadius.circular(10),
          ),
          child: CupertinoTextField(
            controller: controller,
            placeholder: placeholder,
            maxLines: maxLines,
            padding: const EdgeInsets.all(12),
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF1C1C1E),
            ),
            placeholderStyle: const TextStyle(
              fontSize: 15,
              color: Color(0xFFC7C7CC),
            ),
            decoration: const BoxDecoration(),
          ),
        ),
      ],
    );
  }

  Widget _buildPatientSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Assign to Patient',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Color(0xFF8E8E93),
            fontFamily: '.SF Pro Text',
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: _showPatientPicker,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF9F9FB),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _selectedPatient?['name'] ??
                        _selectedPatient?['full_name'] ??
                        'Select patient (optional)',
                    style: TextStyle(
                      fontSize: 15,
                      color: _selectedPatient != null
                          ? const Color(0xFF1C1C1E)
                          : const Color(0xFFC7C7CC),
                    ),
                  ),
                ),
                const Icon(
                  CupertinoIcons.chevron_down,
                  size: 16,
                  color: Color(0xFFC7C7CC),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPatientReferencePanel() {
    if (_loadingPatientData) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Center(child: CupertinoActivityIndicator()),
      );
    }

    final patient = _selectedPatient!;

    // Safe conversion of numeric values (might be int or double)
    final calorieGoal = (_patientGoals['calorie_goal'] is int)
        ? (_patientGoals['calorie_goal'] as int).toDouble()
        : _patientGoals['calorie_goal'] as double;
    final carbGoal = (_patientGoals['carb_goal'] is int)
        ? (_patientGoals['carb_goal'] as int).toDouble()
        : _patientGoals['carb_goal'] as double;
    final proteinGoal = (_patientGoals['protein_goal'] is int)
        ? (_patientGoals['protein_goal'] as int).toDouble()
        : _patientGoals['protein_goal'] as double;
    final fatGoal = (_patientGoals['fat_goal'] is int)
        ? (_patientGoals['fat_goal'] as int).toDouble()
        : _patientGoals['fat_goal'] as double;

    // Get weight data from API response (real database data)
    // Handle both numeric and string types from API
    double parseWeight(dynamic value) {
      if (value == null) return 0.0;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) {
        final parsed = double.tryParse(value);
        return parsed ?? 0.0;
      }
      return 0.0;
    }

    final currentWeight = parseWeight(patient['currentWeight']);
    final weightGoal = parseWeight(patient['targetWeight']);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header - softer gradient
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF667eea).withValues(alpha: 0.85),
                  const Color(0xFF764ba2).withValues(alpha: 0.75),
                ],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22),
                topRight: Radius.circular(22),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    CupertinoIcons.person_fill,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Patient Reference',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFamily: '.SF Pro Text',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        patient['name'] ?? patient['full_name'] ?? 'Unknown',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          fontFamily: '.SF Pro Text',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Patient Info
                _buildInfoCard(
                  icon: CupertinoIcons.person_circle,
                  iconColor: const Color(0xFF667eea),
                  title: 'Patient Information',
                  children: [
                    _buildInfoRow('Name', patient['name'] ?? patient['full_name'] ?? '-'),
                    _buildInfoRow('Age', patient['age'] != null ? '${patient['age']} years old' : '-'),
                    _buildInfoRow('Gender', patient['gender'] ?? '-'),
                    _buildInfoRow('Health Goal', patient['healthGoal'] ?? '-'),
                  ],
                ),

                const SizedBox(height: 16),

                // Weight Management & Body Metrics
                _buildInfoCard(
                  icon: CupertinoIcons.chart_bar_square,
                  iconColor: const Color(0xFF5856D6),
                  title: 'Weight Management',
                  children: [
                    _buildInfoRow('Current Weight', currentWeight > 0 ? '${currentWeight.toStringAsFixed(1)} kg' : '-'),
                    _buildInfoRow('Target Weight', weightGoal > 0 ? '${weightGoal.toStringAsFixed(1)} kg' : '-'),
                    if (patient['height'] != null)
                      _buildInfoRow('Height', '${patient['height']} cm'),
                    if (currentWeight > 0 && weightGoal > 0)
                      _buildInfoRow(
                        'Goal',
                        currentWeight > weightGoal
                            ? 'Lose ${(currentWeight - weightGoal).toStringAsFixed(1)} kg'
                            : currentWeight < weightGoal
                                ? 'Gain ${(weightGoal - currentWeight).toStringAsFixed(1)} kg'
                                : 'Maintain weight',
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // Daily Nutritional Goals
                _buildInfoCard(
                  icon: CupertinoIcons.chart_bar_circle,
                  iconColor: const Color(0xFFFF9500),
                  title: 'Daily Nutritional Goals',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildGoalChip(
                            label: 'Calories',
                            value: '${calorieGoal.toInt()} kcal',
                            icon: CupertinoIcons.flame_fill,
                            color: const Color(0xFFFF9500),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildGoalChip(
                            label: 'Carbs',
                            value: '${carbGoal.toInt()}g',
                            icon: CupertinoIcons.square_grid_3x2,
                            color: const Color(0xFF34C759),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildGoalChip(
                            label: 'Protein',
                            value: '${proteinGoal.toInt()}g',
                            icon: CupertinoIcons.star_fill,
                            color: const Color(0xFF007AFF),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildGoalChip(
                            label: 'Fat',
                            value: '${fatGoal.toInt()}g',
                            icon: CupertinoIcons.drop_fill,
                            color: const Color(0xFFFF3B30),
                          ),
                        ),
                      ],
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

  Widget _buildInfoCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9FB),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                  fontFamily: '.SF Pro Text',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF8E8E93),
              fontFamily: '.SF Pro Text',
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF1C1C1E),
              fontFamily: '.SF Pro Text',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalChip({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w500,
                  fontFamily: '.SF Pro Text',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
              fontFamily: '.SF Pro Text',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCard(int dayNumber) {
    final dayName = _dayNames[dayNumber - 1];
    final totalCalories = _calculateDayCalories(dayNumber);
    final targetCaloriesNum = _patientGoals['calorie_goal'];
    final targetCalories = (targetCaloriesNum is int)
        ? targetCaloriesNum
        : (targetCaloriesNum as double).toInt();
    final percentage = targetCalories > 0 ? (totalCalories / targetCalories * 100).clamp(0, 100).toInt() : 0;
    final dayColor = _getDayColor(dayNumber);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22), // iOS larger radius
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Day Header with softer gradient
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  dayColor.withValues(alpha: 0.85), // Reduced opacity
                  dayColor.withValues(alpha: 0.65),
                ],
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22),
                topRight: Radius.circular(22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            CupertinoIcons.calendar,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          dayName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            fontFamily: '.SF Pro Text',
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$totalCalories / $targetCalories kcal',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$percentage% of goal',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // iOS-style progress bar
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: (percentage / 100).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Meals
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ..._mealTypes.asMap().entries.map((entry) {
                  final index = entry.key;
                  final mealType = entry.value;
                  return Column(
                    children: [
                      if (index > 0) const SizedBox(height: 14),
                      _buildMealEntry(dayNumber, mealType),
                    ],
                  );
                }),

                const SizedBox(height: 20),

                // Daily Summary - checkpoint feel
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9F9FB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF34C759).withValues(alpha: 0.2),
                      width: 1,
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
                              color: const Color(0xFF34C759).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              color: Color(0xFF34C759),
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Daily Summary',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                              fontFamily: '.SF Pro Text',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Calories',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                          Text(
                            '$totalCalories kcal',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Remaining',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: totalCalories > targetCalories
                                  ? const Color(0xFFFF3B30).withValues(alpha: 0.12)
                                  : const Color(0xFF34C759).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              '${targetCalories - totalCalories} kcal',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: totalCalories > targetCalories
                                    ? const Color(0xFFFF3B30)
                                    : const Color(0xFF34C759),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Copy From button - secondary action card style
                if (dayNumber > 1)
                  GestureDetector(
                    onTap: () {
                      showCupertinoModalPopup(
                        context: context,
                        builder: (context) => CupertinoActionSheet(
                          title: const Text('Copy meals from...'),
                          actions: List.generate(
                            dayNumber - 1,
                            (index) => CupertinoActionSheetAction(
                              onPressed: () {
                                _copyDayMeals(index + 1, dayNumber);
                                Navigator.pop(context);
                              },
                              child: Text(_dayNames[index]),
                            ),
                          ),
                          cancelButton: CupertinoActionSheetAction(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancel'),
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9F9FB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.doc_on_doc,
                            size: 16,
                            color: Color(0xFF007AFF),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Copy from previous day...',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF007AFF),
                            ),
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
    );
  }

  Widget _buildMealEntry(int dayNumber, String mealType) {
    final entry = _mealEntries[dayNumber]?[mealType];
    final description = entry?['description'] ?? '';
    final calories = entry?['calories'];
    final mealColor = _getMealColor(mealType);

    return Container(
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
          // Meal Header - softer styling
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: mealColor.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _getMealIcon(mealType),
                  size: 18,
                  color: mealColor,
                ),
                const SizedBox(width: 8),
                Text(
                  mealType,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: mealColor,
                    fontFamily: '.SF Pro Text',
                  ),
                ),
                const Spacer(),
                if (calories != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: mealColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      '$calories cal',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: mealColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Description Input - lighter background
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CupertinoTextField(
                  placeholder: 'Enter meal description...',
                  maxLines: 3,
                  controller: TextEditingController(text: description)
                    ..selection = TextSelection.fromPosition(
                      TextPosition(offset: description.length),
                    ),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF1C1C1E),
                  ),
                  placeholderStyle: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFFC7C7CC),
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9F9FB), // Lighter input bg
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.all(12),
                  onChanged: (value) {
                    setState(() {
                      if (!_mealEntries.containsKey(dayNumber)) {
                        _mealEntries[dayNumber] = {};
                      }
                      if (!_mealEntries[dayNumber]!.containsKey(mealType)) {
                        _mealEntries[dayNumber]![mealType] = {};
                      }
                      _mealEntries[dayNumber]![mealType]!['description'] = value;
                    });
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.flame,
                      size: 16,
                      color: mealColor.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CupertinoTextField(
                        placeholder: 'Calories',
                        keyboardType: TextInputType.number,
                        controller: TextEditingController(
                          text: calories?.toString() ?? '',
                        )..selection = TextSelection.fromPosition(
                            TextPosition(offset: calories?.toString().length ?? 0),
                          ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1C1C1E),
                        ),
                        placeholderStyle: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFFC7C7CC),
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9F9FB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        onChanged: (value) {
                          setState(() {
                            if (!_mealEntries.containsKey(dayNumber)) {
                              _mealEntries[dayNumber] = {};
                            }
                            if (!_mealEntries[dayNumber]!.containsKey(mealType)) {
                              _mealEntries[dayNumber]![mealType] = {};
                            }
                            _mealEntries[dayNumber]![mealType]!['calories'] =
                                int.tryParse(value);
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'kcal',
                      style: TextStyle(
                        fontSize: 13,
                        color: const Color(0xFF8E8E93).withValues(alpha: 0.8),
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

  Color _getDayColor(int dayNumber) {
    const colors = [
      Color(0xFF667eea), // Monday - Purple
      Color(0xFFFF6B6B), // Tuesday - Red
      Color(0xFF4ECDC4), // Wednesday - Teal
      Color(0xFFFFA500), // Thursday - Orange
      Color(0xFF95E1D3), // Friday - Mint
      Color(0xFFF38181), // Saturday - Pink
      Color(0xFFAA96DA), // Sunday - Lavender
    ];
    return colors[(dayNumber - 1) % colors.length];
  }

  IconData _getMealIcon(String mealType) {
    switch (mealType) {
      case 'Breakfast':
        return CupertinoIcons.sunrise_fill;
      case 'Snack':
        return CupertinoIcons.heart_fill;
      case 'Lunch':
        return CupertinoIcons.sun_max_fill;
      case 'Dinner':
        return CupertinoIcons.moon_stars_fill;
      case 'Dessert':
        return CupertinoIcons.sparkles;
      default:
        return CupertinoIcons.square_fill;
    }
  }

  Color _getMealColor(String mealType) {
    switch (mealType) {
      case 'Breakfast':
        return const Color(0xFFFF9500);
      case 'Snack':
        return const Color(0xFF34C759);
      case 'Lunch':
        return const Color(0xFF007AFF);
      case 'Dinner':
        return const Color(0xFF5856D6);
      case 'Dessert':
        return const Color(0xFFFF3B30);
      default:
        return const Color(0xFF8E8E93);
    }
  }
}
