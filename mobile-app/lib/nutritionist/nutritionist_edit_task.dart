import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/models/nutritionist_task.dart';
import 'state/nutritionist_task_store.dart';

class NutritionistEditTask extends StatefulWidget {
  final NutritionistTask task;
  final int nutritionistId;

  const NutritionistEditTask({
    super.key,
    required this.task,
    required this.nutritionistId,
  });

  @override
  State<NutritionistEditTask> createState() => _NutritionistEditTaskState();
}

class _NutritionistEditTaskState extends State<NutritionistEditTask> {
  final TextEditingController _taskDescriptionController =
      TextEditingController();
  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  String? _selectedClient;
  TaskPriority _selectedPriority = TaskPriority.medium;
  bool _setReminder = true;
  bool _repeatTask = false;
  String? _selectedFrequency;
  DateTime? _recurrenceEndDate;
  late final NutritionistTaskStore _taskStore;

  // Sample clients list
  final List<String> _clients = [
    'Sarah Smith',
    'John Doe',
    'Jane Doe',
    'Maria Garcia',
    'Jordan Smith',
    'Multiple clients',
    'Admin',
  ];

  final List<String> _frequencies = ['Daily', 'Weekly', 'Monthly'];

  @override
  void initState() {
    super.initState();
    _taskStore = NutritionistTaskStore.instance;
    final task = widget.task;
    _taskDescriptionController.text = task.title;
    if (task.dueAt != null) {
      _dueDate = task.dueAt;
      _dueTime = TimeOfDay.fromDateTime(task.dueAt!);
    }
    _selectedClient = task.assignedTo;
    _selectedPriority = task.priority;
    _setReminder = task.hasReminder;
    _repeatTask = task.recurrence != null && task.recurrence!.isNotEmpty;
    _selectedFrequency = _displayFrequency(task.recurrence);
    _recurrenceEndDate = task.recurrenceEndsAt;
  }

  @override
  void dispose() {
    _taskDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2000),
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

  Future<void> _selectEndDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _recurrenceEndDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _recurrenceEndDate = picked;
      });
    }
  }

  void _saveChanges() {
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

    final recurrenceValue = _repeatTask
        ? (_selectedFrequency ?? _frequencies.first).toLowerCase()
        : null;

    final draft = NutritionistTaskDraft(
      title: description,
      dueAt: dueAt,
      assignedTo: _selectedClient,
      recurrence: recurrenceValue,
      recurrenceEndsAt: _repeatTask ? _recurrenceEndDate : null,
      hasReminder: _setReminder,
      priority: _selectedPriority,
      isCompleted: widget.task.isCompleted,
    );

    CustomDialogs.showLoadingDialog(context, message: 'Updating task...');
    _taskStore
        .updateTask(
          nutritionistId: widget.nutritionistId,
          taskId: widget.task.id,
          draft: draft,
        )
        .then((_) {
          if (!mounted) return;
          Navigator.of(context).pop();
          CustomDialogs.showSuccessSnackBar(
            context,
            'Task updated successfully',
          );
          Navigator.of(context).pop();
        })
        .catchError((error) {
          if (!mounted) return;
          Navigator.of(context).pop();
          CustomDialogs.showErrorSnackBar(
            context,
            'Failed to update task: $error',
          );
        });
  }

  Future<void> _deleteTask() async {
    final confirmed = await CustomDialogs.showDeleteConfirmationDialog(
      context,
      title: 'Delete Task',
      message:
          'Are you sure you want to delete this task? This action cannot be undone.',
    );
    if (confirmed != true || !mounted) return;

    CustomDialogs.showLoadingDialog(context, message: 'Deleting task...');
    try {
      await _taskStore.deleteTask(
        nutritionistId: widget.nutritionistId,
        taskId: widget.task.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      CustomDialogs.showSuccessSnackBar(
        context,
        'Task deleted successfully',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      CustomDialogs.showErrorSnackBar(context, 'Failed to delete task: $e');
    }
  }

  String? _displayFrequency(String? value) {
    switch (value?.toLowerCase()) {
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      default:
        return value;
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
                        'Edit Task',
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
                        maxLines: 3,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Client Linked
                    const Text(
                      'Client Linked',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5A5A5A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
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
                            const Text(
                              'Select Client',
                              style: TextStyle(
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
                          return _clients.map((String client) {
                            return Row(
                              children: [
                                const Icon(
                                  Icons.person_outline,
                                  size: 20,
                                  color: Color(0xFF8A8F98),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  client,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            );
                          }).toList();
                        },
                        items: _clients.map((String client) {
                          return DropdownMenuItem<String>(
                            value: client,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline,
                                    size: 20,
                                    color: Color(0xFF8A8F98),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    client,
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
                        onChanged: (String? newValue) {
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
                                              : 'Select Date',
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

                    // Set Reminder and Repeat Task
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          // Set Reminder
                          Padding(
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
                          // Divider
                          const Divider(height: 1, indent: 48),
                          // Repeat Task
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.repeat,
                                  size: 20,
                                  color: _repeatTask
                                      ? const Color(0xFF3A86FF)
                                      : const Color(0xFF8A8F98),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Repeat Task',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: _repeatTask,
                                  onChanged: (bool value) {
                                    setState(() {
                                      _repeatTask = value;
                                      if (!value) {
                                        _selectedFrequency = null;
                                        _recurrenceEndDate = null;
                                      }
                                    });
                                  },
                                  activeThumbColor: const Color(0xFF3A86FF),
                                ),
                              ],
                            ),
                          ),
                          // Frequency & End Date (shown when repeat is on)
                          if (_repeatTask) ...[
                            const Divider(height: 1, indent: 48),
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Frequency
                                  const Text(
                                    'Frequency',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF5A5A5A),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: lightGray,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: DropdownButton<String>(
                                      value:
                                          _selectedFrequency ?? _frequencies[0],
                                      isExpanded: true,
                                      underline: const SizedBox(),
                                      icon: const Icon(
                                        Icons.keyboard_arrow_down,
                                        color: Color(0xFF8A8F98),
                                      ),
                                      dropdownColor: Colors.white,
                                      menuMaxHeight: 300,
                                      borderRadius: BorderRadius.circular(12),
                                      items: _frequencies.map((
                                        String frequency,
                                      ) {
                                        return DropdownMenuItem<String>(
                                          value: frequency,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            child: Text(
                                              frequency,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.black87,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (String? newValue) {
                                        setState(() {
                                          _selectedFrequency = newValue;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // End Date
                                  const Text(
                                    'End Date',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF5A5A5A),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  InkWell(
                                    onTap: () => _selectEndDate(context),
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: lightGray,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 20,
                                            color: Color(0xFF3A86FF),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _recurrenceEndDate != null
                                                  ? DateFormat(
                                                      'd MMM yyyy',
                                                    ).format(
                                                      _recurrenceEndDate!,
                                                    )
                                                  : 'Select Date',
                                              style: TextStyle(
                                                fontSize: 14,
                                                color:
                                                    _recurrenceEndDate != null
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
                        ],
                      ),
                    ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),

          // Action Buttons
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Save Changes Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saveChanges,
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
                        'Save Changes',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Delete Task Button
                  TextButton(
                    onPressed: _deleteTask,
                    child: const Text(
                      'Delete Task',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                  ),
                ],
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
                color: isSelected
                    ? (label == 'Medium' ? Colors.white : color)
                    : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
