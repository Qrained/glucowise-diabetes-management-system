import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../config/api.dart';
import '../../services/api_service.dart';
import '../../widgets/custom_dialogs.dart';
import '../../widgets/ios_back_button.dart';
import '../../utils/swipeable_page_route.dart';
import 'create_meal_plan_template_page_vertical.dart';
import '../../services/meal_plan_pdf_service.dart';

class MealPlanTemplatesPage extends StatefulWidget {
  final int nutritionistId;
  final int? patientId;
  final String? patientName;

  const MealPlanTemplatesPage({
    super.key,
    required this.nutritionistId,
    this.patientId,
    this.patientName,
  });

  @override
  State<MealPlanTemplatesPage> createState() => _MealPlanTemplatesPageState();
}

class _MealPlanTemplatesPageState extends State<MealPlanTemplatesPage> {
  List<Map<String, dynamic>> _templates = [];
  bool _isLoading = true;
  String? _error;
  int? _generatingPdfForTemplate;

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates',
      );
      final response = await http.get(uri, headers: ApiService.noCacheHeaders).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _templates = List<Map<String, dynamic>>.from(data);
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _error = 'Failed to load templates';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error loading templates: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteTemplate(int templateId) async {
    final confirmed = await CustomDialogs.showConfirmationDialog(
      context,
      title: 'Delete Template',
      message: 'Are you sure you want to delete this meal plan template?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      confirmColor: Colors.red,
    );

    if (confirmed != true) return;

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates/$templateId',
      );
      final response = await http
          .delete(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (mounted) {
          CustomDialogs.showSuccessSnackBar(
            context,
            'Template deleted successfully',
          );
          _loadTemplates();
        }
      } else {
        if (mounted) {
          CustomDialogs.showErrorSnackBar(context, 'Failed to delete template');
        }
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Error deleting template: ${e.toString()}',
        );
      }
    }
  }

  Future<void> _assignTemplateToPatient(int templateId) async {
    if (widget.patientId == null) {
      CustomDialogs.showErrorSnackBar(context, 'No patient selected');
      return;
    }

    final confirmed = await CustomDialogs.showConfirmationDialog(
      context,
      title: 'Assign Meal Plan',
      message: 'Assign this meal plan template to ${widget.patientName ?? "the patient"}?',
      confirmText: 'Assign',
      cancelText: 'Cancel',
      confirmColor: CupertinoColors.activeBlue,
    );

    if (confirmed != true) return;

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/api/nutritionists/${widget.nutritionistId}/meal-plan-templates/$templateId/assign',
      );
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode({'patient_id': widget.patientId}),
          )
          .timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (response.statusCode == 200) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'Meal plan assigned successfully!',
        );
        Navigator.of(context).pop();
      } else {
        final decoded = json.decode(response.body);
        CustomDialogs.showErrorSnackBar(
          context,
          decoded['error'] ?? 'Failed to assign meal plan',
        );
      }
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(
        context,
        'Error assigning meal plan: ${e.toString()}',
      );
    }
  }

  Future<void> _downloadTemplatePdf(Map<String, dynamic> template) async {
    final templateId = template['id'] as int;

    setState(() {
      _generatingPdfForTemplate = templateId;
    });

    try {
      final entries = (template['entries'] as List?) ?? [];

      final Map<int, Map<String, Map<String, dynamic>>> organizedEntries = {};
      for (var entry in entries) {
        final dayNumber = entry['day_number'] as int;
        final mealType = entry['meal_type'] as String;
        if (!organizedEntries.containsKey(dayNumber)) {
          organizedEntries[dayNumber] = {};
        }
        organizedEntries[dayNumber]![mealType] = {
          'description': entry['meal_description'] ?? '',
          'calories': entry['calories'],
        };
      }

      String patientName = 'Patient';
      final assignedPatientId = template['assigned_patient_id'];
      if (assignedPatientId != null) {
        patientName = 'Patient';
      }

      await MealPlanPdfService.generateAndSharePdf(
        templateName: template['name'] as String? ?? 'Meal Plan',
        durationDays: template['duration_days'] as int? ?? 7,
        patientName: patientName,
        organizedEntries: organizedEntries,
        targetCalories: template['target_calories'] as int? ?? 0,
        targetCarbs: template['target_carbs'] as int? ?? 0,
        targetProtein: template['target_protein'] as int? ?? 0,
        targetFat: template['target_fat'] as int? ?? 0,
        nutritionistNote: template['nutritionist_note'] as String?,
        nutritionistName: null,
        weekNumber: null,
      );

      if (mounted) {
        CustomDialogs.showSuccessSnackBar(
          context,
          'PDF generated successfully!',
        );
      }
    } catch (e) {
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to generate PDF: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _generatingPdfForTemplate = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7), // iOS system background
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: Text(
          widget.patientId != null
              ? 'Assign Meal Plan'
              : 'Meal Plans',
          style: const TextStyle(
            fontFamily: '.SF Pro Text',
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        toolbarHeight: 56,
        centerTitle: true,
        actions: widget.patientId == null
            ? [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      Navigator.of(context)
                          .push(
                            SwipeablePageRoute.create(
                              builder: (_) => CreateMealPlanTemplatePageVertical(
                                nutritionistId: widget.nutritionistId,
                              ),
                            ),
                          )
                          .then((_) => _loadTemplates());
                    },
                    child: const Icon(
                      CupertinoIcons.add,
                      color: CupertinoColors.activeBlue,
                      size: 24,
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadTemplates,
          child: _isLoading
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 100),
                    Center(child: CupertinoActivityIndicator()),
                  ],
                )
              : _error != null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.exclamationmark_triangle,
                            size: 48,
                            color: CupertinoColors.systemGrey.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            style: const TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 15,
                              color: Color(0xFF8E8E93),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          CupertinoButton(
                            onPressed: _loadTemplates,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : _templates.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            CupertinoIcons.doc_text,
                            size: 56,
                            color: CupertinoColors.systemGrey.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No meal plans yet',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1C1C1E),
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Create your first meal plan template',
                            style: TextStyle(
                              fontFamily: '.SF Pro Text',
                              fontSize: 14,
                              color: Color(0xFF8E8E93),
                            ),
                          ),
                          const SizedBox(height: 28),
                          CupertinoButton(
                            color: CupertinoColors.activeBlue,
                            borderRadius: BorderRadius.circular(14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 12,
                            ),
                            onPressed: () {
                              Navigator.of(context)
                                  .push(
                                    SwipeablePageRoute.create(
                                      builder: (_) => CreateMealPlanTemplatePageVertical(
                                        nutritionistId: widget.nutritionistId,
                                      ),
                                    ),
                                  )
                                  .then((_) => _loadTemplates());
                            },
                            child: const Text(
                              'Create Template',
                              style: TextStyle(
                                fontFamily: '.SF Pro Text',
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  itemCount: _templates.length,
                  itemBuilder: (context, index) {
                    final template = _templates[index];
                    return _SwipeableTemplateCard(
                      template: template,
                      isAssignMode: widget.patientId != null,
                      onTap: () {
                        if (widget.patientId != null) {
                          _assignTemplateToPatient(template['id']);
                        } else {
                          Navigator.of(context)
                              .push(
                                SwipeablePageRoute.create(
                                  builder: (_) => CreateMealPlanTemplatePageVertical(
                                    nutritionistId: widget.nutritionistId,
                                    template: template,
                                  ),
                                ),
                              )
                              .then((_) => _loadTemplates());
                        }
                      },
                      onAssign: widget.patientId != null
                          ? () => _assignTemplateToPatient(template['id'])
                          : null,
                      onDelete: () => _deleteTemplate(template['id']),
                      onDownloadPdf: () => _downloadTemplatePdf(template),
                      isGeneratingPdf: _generatingPdfForTemplate == template['id'],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _SwipeableTemplateCard extends StatelessWidget {
  final Map<String, dynamic> template;
  final bool isAssignMode;
  final VoidCallback onTap;
  final VoidCallback? onAssign;
  final VoidCallback onDelete;
  final VoidCallback onDownloadPdf;
  final bool isGeneratingPdf;

  const _SwipeableTemplateCard({
    required this.template,
    required this.isAssignMode,
    required this.onTap,
    this.onAssign,
    required this.onDelete,
    required this.onDownloadPdf,
    required this.isGeneratingPdf,
  });

  @override
  Widget build(BuildContext context) {
    final name = template['name'] ?? 'Untitled Template';
    final description = template['description'] ?? '';
    final duration = template['duration_days'] ?? 0;
    final targetCalories = template['target_calories'] ?? 0;

    // Wrap in Dismissible for swipe actions (iOS style)
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Dismissible(
        key: Key('template_${template['id']}'),
        direction: isAssignMode
            ? DismissDirection.none
            : DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.endToStart) {
            // Swipe left - Delete
            onDelete();
            return false; // Don't actually dismiss, let the delete function handle it
          } else if (direction == DismissDirection.startToEnd) {
            // Swipe right - Download PDF
            onDownloadPdf();
            return false;
          }
          return false;
        },
        background: Container(
          decoration: BoxDecoration(
            color: CupertinoColors.activeBlue,
            borderRadius: BorderRadius.circular(22),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 24),
          child: const Icon(
            CupertinoIcons.arrow_down_doc,
            color: Colors.white,
            size: 22,
          ),
        ),
        secondaryBackground: Container(
          decoration: BoxDecoration(
            color: CupertinoColors.destructiveRed,
            borderRadius: BorderRadius.circular(22),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          child: const Icon(
            CupertinoIcons.trash,
            color: Colors.white,
            size: 22,
          ),
        ),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF000000).withValues(alpha: 0.04),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    name,
                    style: const TextStyle(
                      fontFamily: '.SF Pro Text',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                      letterSpacing: -0.3,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  // Description
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: const TextStyle(
                        fontFamily: '.SF Pro Text',
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF8E8E93),
                        height: 1.3,
                        decoration: TextDecoration.none,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Info pills
                  Row(
                    children: [
                      if (duration > 0) ...[
                        _InfoPill(
                          icon: CupertinoIcons.calendar,
                          label: '$duration days',
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (targetCalories > 0) ...[
                        _InfoPill(
                          icon: CupertinoIcons.flame,
                          label: '$targetCalories kcal',
                          color: const Color(0xFFFF9500),
                        ),
                      ],
                    ],
                  ),
                  // Assign button (only in assign mode)
                  if (isAssignMode && onAssign != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        color: CupertinoColors.activeBlue,
                        borderRadius: BorderRadius.circular(12),
                        onPressed: onAssign,
                        child: const Text(
                          'Assign to Patient',
                          style: TextStyle(
                            fontFamily: '.SF Pro Text',
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _InfoPill({
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pillColor = color ?? const Color(0xFF007AFF);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: pillColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(100), // Fully rounded pill
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: pillColor.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontFamily: '.SF Pro Text',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: pillColor.withValues(alpha: 0.9),
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}
