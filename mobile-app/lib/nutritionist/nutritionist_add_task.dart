import 'package:flutter/material.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/models/nutritionist_task.dart';
import 'state/nutritionist_task_store.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/nutritionist/patients/patient_service.dart';
import 'package:glucosewise_new/nutritionist/patients/patient_model.dart';
import 'package:glucosewise_new/services/notification_service.dart';

class NutritionistAddTask extends StatefulWidget {
  final int nutritionistId;

  const NutritionistAddTask({super.key, required this.nutritionistId});

  @override
  State<NutritionistAddTask> createState() => _NutritionistAddTaskState();
}

class _NutritionistAddTaskState extends State<NutritionistAddTask> {
  final TextEditingController _taskDescriptionController =
      TextEditingController();
  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  String? _selectedClient;
  TaskPriority _selectedPriority = TaskPriority.medium;
  bool _setReminder = true;

  List<PatientModel> _clients = [];
  bool _loadingClients = true;

  @override
  void initState() {
    super.initState();
    _loadClients();
  }

  @override
  void dispose() {
    _taskDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadClients() async {
    try {
      final clients = await PatientService.getPatients(
        widget.nutritionistId,
        filter: 'approved',
      );
      setState(() {
        _clients = clients;
        _loadingClients = false;
      });
    } catch (e) {
      setState(() {
        _loadingClients = false;
      });
      if (mounted) {
        CustomDialogs.showErrorSnackBar(
          context,
          'Failed to load clients: $e',
        );
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _dueDate = picked;
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        _dueTime = picked;
      });
    }
  }



  Future<void> _saveTask() async {
    final description = _taskDescriptionController.text.trim();
    if (description.isEmpty) {
      CustomDialogs.showErrorSnackBar(
        context,
        'Please enter a task description.',
      );
      return;
    }

    DateTime? dueAt;
    if (_dueDate != null) {
      final time = _dueTime ?? const TimeOfDay(hour: 9, minute: 0);
      dueAt = DateTime(
        _dueDate!.year,
        _dueDate!.month,
        _dueDate!.day,
        time.hour,
        time.minute,
      );
    }

    final draft = NutritionistTaskDraft(
      title: description,
      dueAt: dueAt,
      assignedTo: _selectedClient,
      recurrence: null,
      recurrenceEndsAt: null,
      hasReminder: _setReminder,
      priority: _selectedPriority,
    );

    CustomDialogs.showLoadingDialog(context, message: 'Saving task...');
    try {
      final createdTask = await NutritionistTaskStore.instance.createTask(
        nutritionistId: widget.nutritionistId,
        draft: draft,
      );
      
      if (createdTask != null && _setReminder && dueAt != null) {
        await _scheduleTaskNotification(createdTask.id, description, dueAt);
      }
      
      if (!mounted) return;
      Navigator.of(context).pop();
      CustomDialogs.showSuccessSnackBar(context, 'Task saved successfully');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      CustomDialogs.showErrorSnackBar(context, 'Failed to save task: $e');
    }
  }

  Future<void> _scheduleTaskNotification(
    int taskId,
    String title,
    DateTime dueAt,
  ) async {
    try {
      final notificationService = NotificationService();
      await notificationService.initialize();
      await notificationService.scheduleTaskReminder(
        taskId: taskId,
        title: title,
        dueAt: dueAt,
      );
    } catch (e) {
      debugPrint('Failed to schedule notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    const lightGray = Color(0xFFF4F6F8);

    return Scaffold(
      backgroundColor: lightGray,
      body: Column(
        children: [
          // Header
          Container(
            color: Colors.white,
            padding: const EdgeInsets.only(top: 8),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    const IOSBackButton(),
                    const Expanded(
                      child: Text(
                        'Add Task & Reminder',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    // Invisible back button to center the title
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ),
          ),

          // Main Content
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Task Description
                    const Text(
                      'Task Description',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5A5A5A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: _taskDescriptionController,
                        decoration: const InputDecoration(
                          hintText: 'e.g., Follow up with Jane Doe',
                          hintStyle: TextStyle(
                            color: Color(0xFFB0B6BE),
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Due Date and Time
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Due Date',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF5A5A5A),
                                ),
                              ),
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () => _selectDate(context),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 20,
                                        color: Color(0xFF8A8F98),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _dueDate != null
                                              ? DateFormat(
                                                  'd MMM yyyy',
                                                ).format(_dueDate!)
                                              : 'Select date',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: _dueDate != null
                                                ? Colors.black87
                                                : const Color(0xFFB0B6BE),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Time',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF5A5A5A),
                                ),
                              ),
                              const SizedBox(height: 8),
                              InkWell(
                                onTap: () => _selectTime(context),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.access_time_outlined,
                                        size: 20,
                                        color: Color(0xFF8A8F98),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _dueTime != null
                                              ? _dueTime!.format(context)
                                              : 'Select Time',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: _dueTime != null
                                                ? Colors.black87
                                                : const Color(0xFFB0B6BE),
                                          ),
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

                    const SizedBox(height: 24),

                    // Link to Client
                    const Text(
                      'Link to Client',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5A5A5A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _loadingClients
                        ? Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: DropdownButton<String>(
                              value: _selectedClient,
                              hint: Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline,
                                    size: 20,
                                    color: Color(0xFF8A8F98),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _clients.isEmpty
                                        ? 'No approved clients'
                                        : 'Select Client',
                                    style: const TextStyle(
                                      color: Color(0xFFB0B6BE),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              isExpanded: true,
                              underline: const SizedBox(),
                              icon: const Icon(
                                Icons.keyboard_arrow_down,
                                color: Color(0xFF8A8F98),
                              ),
                              dropdownColor: Colors.white,
                              menuMaxHeight: 300,
                              borderRadius: BorderRadius.circular(12),
                              selectedItemBuilder: (BuildContext context) {
                                return _clients.map((PatientModel client) {
                                  return Row(
                                    children: [
                                      const Icon(
                                        Icons.person_outline,
                                        size: 20,
                                        color: Color(0xFF8A8F98),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        client.name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList();
                              },
                              items: _clients.map((PatientModel client) {
                                return DropdownMenuItem<String>(
                                  value: client.name,
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.person_outline,
                                          size: 20,
                                          color: Color(0xFF8A8F98),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          client.name,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: _clients.isEmpty
                                  ? null
                                  : (String? newValue) {
                                      setState(() {
                                        _selectedClient = newValue;
                                      });
                                    },
                            ),
                          ),

                    const SizedBox(height: 24),

                    // Priority Level
                    const Text(
                      'Priority Level',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5A5A5A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _PriorityButton(
                            label: 'Low',
                            color: Colors.green,
                            isSelected: _selectedPriority == TaskPriority.low,
                            onTap: () {
                              setState(() {
                                _selectedPriority = TaskPriority.low;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PriorityButton(
                            label: 'Medium',
                            color: Colors.orange,
                            isSelected:
                                _selectedPriority == TaskPriority.medium,
                            onTap: () {
                              setState(() {
                                _selectedPriority = TaskPriority.medium;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _PriorityButton(
                            label: 'High',
                            color: Colors.red,
                            isSelected: _selectedPriority == TaskPriority.high,
                            onTap: () {
                              setState(() {
                                _selectedPriority = TaskPriority.high;
                              });
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Set Reminder
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notifications_active,
                              size: 20,
                              color: Color(0xFF3A86FF),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Set Reminder',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            Switch(
                              value: _setReminder,
                              onChanged: (bool value) {
                                setState(() {
                                  _setReminder = value;
                                });
                              },
                              activeThumbColor: const Color(0xFF3A86FF),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),

          // Save Button
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saveTask,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3A86FF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Save',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Priority Button Widget
class _PriorityButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _PriorityButton({
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
