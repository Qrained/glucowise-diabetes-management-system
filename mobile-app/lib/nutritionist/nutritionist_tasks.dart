import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:glucosewise_new/models/nutritionist_task.dart';
import 'package:glucosewise_new/widgets/custom_dialogs.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'nutritionist_add_task.dart';
import 'nutritionist_edit_task.dart';
import 'state/nutritionist_task_store.dart';

class NutritionistTasks extends StatefulWidget {
  final int nutritionistId;

  const NutritionistTasks({super.key, required this.nutritionistId});

  @override
  State<NutritionistTasks> createState() => _NutritionistTasksState();
}

class _NutritionistTasksState extends State<NutritionistTasks> {
  late final NutritionistTaskStore _taskStore;

  @override
  void initState() {
    super.initState();
    _taskStore = NutritionistTaskStore.instance;
    _taskStore.addListener(_onStoreChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _taskStore.loadTasks(nutritionistId: widget.nutritionistId);
    });
  }

  @override
  void dispose() {
    _taskStore.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  List<NutritionistTask> get _tasks => _taskStore.tasks;

  Future<void> _toggleTaskCompletion(NutritionistTask task) async {
    final newStatus = !task.isCompleted;
    try {
      await _taskStore.toggleCompletion(
        nutritionistId: widget.nutritionistId,
        taskId: task.id,
        isCompleted: newStatus,
      );
    } catch (e) {
      if (!mounted) return;
      CustomDialogs.showErrorSnackBar(context, 'Failed to update task: $e');
    }
  }

  Future<void> _deleteTask(NutritionistTask task) async {
    final confirmed = await CustomDialogs.showDeleteConfirmationDialog(
      context,
      title: 'Delete Task',
      message:
          'Are you sure you want to delete "${task.title}"? This action cannot be undone.',
    );

    if (confirmed == true) {
      try {
        await _taskStore.deleteTask(
          nutritionistId: widget.nutritionistId,
          taskId: task.id,
        );
        if (mounted) {
          CustomDialogs.showSuccessSnackBar(
            context,
            'Task deleted successfully',
          );
        }
      } catch (e) {
        if (mounted) {
          CustomDialogs.showErrorSnackBar(context, 'Failed to delete task: $e');
        }
      }
    }
  }

  void _editTask(NutritionistTask task) {
    Navigator.push(
      context,
      SwipeablePageRoute.create(
        builder: (context) => NutritionistEditTask(
          nutritionistId: widget.nutritionistId,
          task: task,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 90,
        leading: const IOSBackButton(),
        title: const Text(
          'Tasks & Reminders',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
            letterSpacing: -0.4,
            decoration: TextDecoration.none,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Main Content
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _taskStore.refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 28,
                  bottom: 16,
                ),
                children: [
                  if (_taskStore.isLoading && _tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CupertinoActivityIndicator()),
                    )
                  else if (_taskStore.error != null && _tasks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        children: [
                          const Icon(
                            CupertinoIcons.exclamationmark_triangle,
                            size: 32,
                            color: Color(0xFFFF3B30),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Failed to load tasks',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _taskStore.error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF6E6E73)),
                          ),
                          const SizedBox(height: 16),
                          CupertinoButton(
                            child: const Text('Retry'),
                            onPressed: () => _taskStore.loadTasks(
                              nutritionistId: widget.nutritionistId,
                              force: true,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_tasks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48, bottom: 48),
                      child: _EmptyStateCard(
                        onTap: () {
                          Navigator.push(
                            context,
                            SwipeablePageRoute.create(
                              builder: (context) => NutritionistAddTask(
                                nutritionistId: widget.nutritionistId,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 48,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 30,
                                offset: const Offset(0, 10),
                                spreadRadius: 0,
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Icon(
                                CupertinoIcons.list_bullet,
                                size: 48,
                                color: const Color(0xFFAEAEB2).withValues(alpha: 0.6),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No tasks yet',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1C1C1E),
                                      decoration: TextDecoration.none,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tap to create one.',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: const Color(
                                        0xFF6E6E73,
                                      ).withValues(alpha: 0.6),
                                      decoration: TextDecoration.none,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    ..._tasks.map(
                      (task) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Slidable(
                          endActionPane: ActionPane(
                            motion: const StretchMotion(),
                            children: [
                              SlidableAction(
                                onPressed: (_) => _editTask(task),
                                backgroundColor: const Color(0xFF3A86FF),
                                foregroundColor: Colors.white,
                                icon: Icons.edit,
                                label: 'Edit',
                                borderRadius: BorderRadius.circular(12),
                              ),
                              SlidableAction(
                                onPressed: (_) => _deleteTask(task),
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                icon: Icons.delete,
                                label: 'Delete',
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                          ),
                          child: _TaskCard(
                            task: task,
                            onToggleCompletion: () =>
                                _toggleTaskCompletion(task),
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 80), // Space for FAB
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            SwipeablePageRoute.create(
              builder: (context) =>
                  NutritionistAddTask(nutritionistId: widget.nutritionistId),
            ),
          );
        },
        backgroundColor: const Color(0xFF007AFF), // iOS Blue
        foregroundColor: Colors.white,
        elevation: 0,
        shape: const CircleBorder(),
        child: const Icon(CupertinoIcons.plus, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}

// Empty State Card with Press Animation
class _EmptyStateCard extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;

  const _EmptyStateCard({required this.onTap, required this.child});

  @override
  State<_EmptyStateCard> createState() => _EmptyStateCardState();
}

class _EmptyStateCardState extends State<_EmptyStateCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.97,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      child: ScaleTransition(scale: _scaleAnimation, child: widget.child),
    );
  }
}

// Task Card Widget (iOS style)
class _TaskCard extends StatelessWidget {
  final NutritionistTask task;
  final VoidCallback onToggleCompletion;

  const _TaskCard({required this.task, required this.onToggleCompletion});

  Color _tagBackground() {
    if (task.isCompleted) {
      return const Color(0xFFF2F2F7);
    }
    // For incomplete tasks, use priority color as background
    switch (task.priority) {
      case TaskPriority.high:
        return const Color(0xFFFF3B30); // Red
      case TaskPriority.medium:
        return const Color(0xFFFF9500); // Orange
      case TaskPriority.low:
        return const Color(0xFFE8F5E9); // Light green
    }
  }

  Color _tagTextColor() {
    if (task.isCompleted) {
      return const Color(0xFF6E6E73);
    }
    // For incomplete tasks, white text for high/medium, dark green for low
    switch (task.priority) {
      case TaskPriority.high:
      case TaskPriority.medium:
        return Colors.white;
      case TaskPriority.low:
        return const Color(0xFF2E7D32); // Dark green
    }
  }

  Color _verticalAccentColor() {
    // Show grey for completed tasks, priority color for incomplete
    if (task.isCompleted) {
      return const Color(0xFF8E8E93); // Grey for completed
    }
    switch (task.priority) {
      case TaskPriority.high:
        return const Color(0xFFFF3B30); // Red
      case TaskPriority.medium:
        return const Color(0xFFFF9500); // Orange
      case TaskPriority.low:
        return const Color(0xFF4CAF50); // Green
    }
  }

  Color _checkboxBorderColor() {
    if (task.isCompleted) {
      return const Color(0xFF6AB4F7); // Grey for completed
    }
    // For incomplete tasks, use priority color
    return _verticalAccentColor();
  }

  Color _checkboxFillColor() {
    if (task.isCompleted) {
      return const Color(0xFF6AB4F7); // Grey fill for completed
    }
    return Colors.transparent; // No fill for incomplete
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      height: 100, // Fixed height to match action buttons
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left border - always show priority color, follows card curve
            Container(
              width: 4,
              decoration: BoxDecoration(color: _verticalAccentColor()),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Center(
                child: GestureDetector(
                  onTap: onToggleCompletion,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _checkboxBorderColor(),
                        width: 2,
                      ),
                      color: _checkboxFillColor(),
                    ),
                    child: task.isCompleted
                        ? const Icon(
                            CupertinoIcons.check_mark,
                            size: 16,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: task.isCompleted
                            ? const Color(0xFF8E8E93)
                            : const Color(0xFF1C1C1E),
                        letterSpacing: -0.2,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.person,
                              size: 13,
                              color: task.isCompleted
                                  ? const Color(0xFF8E8E93)
                                  : const Color(0xFF6E6E73),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                task.assignedTo ?? 'Unassigned',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: task.isCompleted
                                      ? const Color(0xFF8E8E93)
                                      : const Color(0xFF6E6E73),
                                  letterSpacing: -0.1,
                                ),
                                softWrap: true,
                              ),
                            ),
                          ],
                        ),
                        if (task.recurrence != null &&
                            task.recurrence!.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.arrow_2_squarepath,
                                size: 13,
                                color: task.isCompleted
                                    ? const Color(0xFF8E8E93)
                                    : const Color(0xFF6E6E73),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                task.recurrence![0].toUpperCase() +
                                    task.recurrence!.substring(1).toLowerCase(),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: task.isCompleted
                                      ? const Color(0xFF8E8E93)
                                      : const Color(0xFF6E6E73),
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (task.hasReminder && !task.isCompleted)
                    Icon(
                      CupertinoIcons.bell_fill,
                      size: 16,
                      color: const Color(0xFF007AFF), // Blue color for bell
                    ),
                  if (task.hasReminder && !task.isCompleted)
                    const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _tagBackground(),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          task.formattedDueTime != null
                              ? CupertinoIcons.clock
                              : CupertinoIcons.calendar,
                          size: 11,
                          color: _tagTextColor(),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.dueLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _tagTextColor(),
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
