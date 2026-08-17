import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:glucosewise_new/widgets/ios_back_button.dart';
import 'package:glucosewise_new/services/api_service.dart';
import 'package:glucosewise_new/utils/swipeable_page_route.dart';
import 'nutritionist_chat_detail.dart';
import 'nutritionist_tasks.dart';
import 'meal_plans/meal_plan_templates_page.dart';
import 'patients/nutritionist_patient_detail_page.dart';
import 'patients/patient_model.dart';
import 'patients/patient_service.dart';

class NutritionistNotifications extends StatefulWidget {
  final int nutritionistId;

  const NutritionistNotifications({super.key, required this.nutritionistId});

  @override
  State<NutritionistNotifications> createState() =>
      _NutritionistNotificationsState();
}

class _NutritionistNotificationsState extends State<NutritionistNotifications> {
  String _selectedTab = 'All';
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _allNotifications = [];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    // WhatsApp-style: Auto-mark all as read when opening notifications tab
    _autoMarkAllAsRead();
  }

  /// Auto-mark all notifications as read (WhatsApp behavior)
  Future<void> _autoMarkAllAsRead() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      try {
        await ApiService.markAllNotificationsAsRead(
          userId: widget.nutritionistId,
          role: 'nutritionist',
        );
        // Reload to show all as read
        _loadNotifications();
      } catch (e) {
        debugPrint('Failed to auto-mark notifications as read: $e');
      }
    }
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      debugPrint(
        '🔔 Loading notifications for nutritionist ${widget.nutritionistId}',
      );
      final notifications = await ApiService.getNotifications(
        userId: widget.nutritionistId,
        role: 'nutritionist',
      );
      debugPrint('🔔 Received ${notifications.length} notifications');
      if (notifications.isNotEmpty) {
        debugPrint('🔔 First notification: ${notifications[0]}');
      }
      if (mounted) {
        setState(() {
          _allNotifications = notifications;
          _isLoading = false;
        });
        debugPrint(
          '🔔 State updated with ${_allNotifications.length} notifications',
        );
        debugPrint('🔔 Unread count: ${_unreadNotifications.length}');
      }
    } catch (e) {
      debugPrint('🔔 Error loading notifications: $e');
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  List<NotificationData> get _unreadNotifications {
    final filtered = _filteredNotifications
        .where((n) => !(n['isRead'] as bool? ?? false))
        .toList();
    return filtered.map((n) => _mapToNotificationData(n)).toList();
  }

  List<NotificationData> get _readNotifications {
    final filtered = _filteredNotifications
        .where((n) => (n['isRead'] as bool? ?? false))
        .toList();
    return filtered.map((n) => _mapToNotificationData(n)).toList();
  }

  List<Map<String, dynamic>> get _filteredNotifications {
    if (_selectedTab == 'All') {
      return _allNotifications;
    }
    final type = _getTypeFromTab(_selectedTab);
    return _allNotifications.where((n) => n['type'] == type).toList();
  }

  String _getTypeFromTab(String tab) {
    switch (tab) {
      case 'Messages':
        return 'messages';
      case 'Tasks':
        return 'task';
      case 'Progress':
        return 'progress';
      default:
        return tab.toLowerCase();
    }
  }

  NotificationData _mapToNotificationData(Map<String, dynamic> notification) {
    final type = notification['type'] as String? ?? 'general';
    final iconData = _getIconForType(type);
    final colors = _getColorsForType(type);

    return NotificationData(
      id: notification['id'].toString(),
      type: type,
      title: notification['title'] as String? ?? 'Notification',
      content: notification['content'] as String? ?? '',
      timeAgo: notification['timeAgo'] as String? ?? 'Recently',
      icon: iconData,
      iconColor: colors['icon']!,
      backgroundColor: colors['background']!,
      isRead: notification['isRead'] as bool? ?? false,
      relatedId: notification['related_id'] as int?,
      relatedType: notification['related_type'] as String?,
    );
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'messages':
        return CupertinoIcons.bubble_left_bubble_right;
      case 'task':
        return CupertinoIcons.checkmark_circle;
      case 'progress':
        return CupertinoIcons.chart_bar;
      case 'note':
        return CupertinoIcons.doc_text;
      case 'meal_plan':
        return CupertinoIcons.heart;
      default:
        return CupertinoIcons.bell;
    }
  }

  Map<String, Color> _getColorsForType(String type) {
    switch (type) {
      case 'messages':
        return {
          'icon': const Color(0xFF6AB4F7),
          'background': const Color(0xFFE3F2FD),
        };
      case 'task':
        return {
          'icon': const Color(0xFFFFC107),
          'background': const Color(0xFFFFF9C4),
        };
      case 'progress':
        return {
          'icon': const Color(0xFF66BB6A),
          'background': const Color(0xFFE8F5E9),
        };
      case 'note':
        return {
          'icon': const Color(0xFF9C27B0),
          'background': const Color(0xFFF3E5F5),
        };
      case 'meal_plan':
        return {
          'icon': const Color(0xFFFF5722),
          'background': const Color(0xFFFFE0B2),
        };
      default:
        return {
          'icon': const Color(0xFF757575),
          'background': const Color(0xFFF5F5F5),
        };
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await ApiService.markAllNotificationsAsRead(
        userId: widget.nutritionistId,
        role: 'nutritionist',
      );
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mark all as read: $e')),
        );
      }
    }
  }

  Future<void> _markAsRead(int notificationId) async {
    try {
      await ApiService.markNotificationAsRead(
        userId: widget.nutritionistId,
        role: 'nutritionist',
        notificationId: notificationId,
      );
      await _loadNotifications();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to mark as read: $e')));
      }
    }
  }

  // Navigate to the appropriate page based on notification type
  Future<void> _handleNotificationTap(NotificationData notification) async {
    if (!mounted) return;

    // Mark as read if unread
    if (!notification.isRead) {
      final notificationId = int.tryParse(notification.id);
      if (notificationId != null) {
        await _markAsRead(notificationId);
      }
    }

    // Navigate based on notification type
    switch (notification.type) {
      case 'messages':
        if (notification.relatedId != null) {
          final title = notification.title;
          String? patientName;
          if (title.startsWith('New message from ')) {
            patientName = title.substring('New message from '.length);
          } else {
            patientName = 'Patient';
          }
          if (!mounted) return;
          Navigator.push(
            context,
            SwipeablePageRoute.create(
              builder: (context) => NutritionistChatDetail(
                nutritionistId: widget.nutritionistId,
                patientId: notification.relatedId!,
                contactName: patientName ?? 'Patient',
                contactImagePath: null,
              ),
            ),
          );
        }
        break;

      case 'progress':
        // Navigate to patient detail page (progress tab)
        if (notification.relatedId != null) {
          try {
            // Fetch patient info to create PatientModel
            final patients = await PatientService.getPatients(
              widget.nutritionistId,
            );
            final patient = patients.firstWhere(
              (c) => c.id == notification.relatedId,
              orElse: () => PatientModel(
                id: notification.relatedId!,
                name: 'Patient',
                email: '',
                profileImage: null,
                status: 'Active',
                statusColor: '#2DAA60',
                timeAgo: 'Recently',
              ),
            );
            if (!mounted) return;
            Navigator.push(
              context,
              SwipeablePageRoute.create(
                builder: (context) => PatientDetailPage(
                  patient: patient,
                  nutritionistId: widget.nutritionistId,
                ),
              ),
            );
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error loading patient: $e')),
              );
            }
          }
        }
        break;

      case 'task':
        // Navigate to tasks page
        if (!mounted) return;
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) =>
                NutritionistTasks(nutritionistId: widget.nutritionistId),
          ),
        );
        break;

      case 'note':
        // Navigate to patient detail page (notes tab)
        if (notification.relatedId != null) {
          try {
            final patients = await PatientService.getPatients(
              widget.nutritionistId,
            );
            final patient = patients.firstWhere(
              (c) => c.id == notification.relatedId,
              orElse: () => PatientModel(
                id: notification.relatedId!,
                name: 'Patient',
                email: '',
                profileImage: null,
                status: 'Active',
                statusColor: '#2DAA60',
                timeAgo: 'Recently',
              ),
            );
            if (!mounted) return;
            Navigator.push(
              context,
              SwipeablePageRoute.create(
                builder: (context) => PatientDetailPage(
                  patient: patient,
                  nutritionistId: widget.nutritionistId,
                ),
              ),
            );
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error loading patient: $e')),
              );
            }
          }
        }
        break;

      case 'meal_plan':
        // Navigate to meal plan templates page
        if (!mounted) return;
        Navigator.push(
          context,
          SwipeablePageRoute.create(
            builder: (context) =>
                MealPlanTemplatesPage(nutritionistId: widget.nutritionistId),
          ),
        );
        break;

      default:
        // For unknown types, just mark as read
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    const lightGray = Color(0xFFF4F6F8);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Header
          Container(
            color: lightGray,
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
                        'Notifications',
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
            child: RefreshIndicator(
              onRefresh: _loadNotifications,
              color: const Color(0xFF007AFF),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // Category Tabs
                    Row(
                      children: [
                        Expanded(
                          child: _CategoryTab(
                            label: 'All',
                            isSelected: _selectedTab == 'All',
                            onTap: () {
                              setState(() {
                                _selectedTab = 'All';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CategoryTab(
                            label: 'Messages',
                            isSelected: _selectedTab == 'Messages',
                            onTap: () {
                              setState(() {
                                _selectedTab = 'Messages';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CategoryTab(
                            label: 'Tasks',
                            isSelected: _selectedTab == 'Tasks',
                            onTap: () {
                              setState(() {
                                _selectedTab = 'Tasks';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CategoryTab(
                            label: 'Progress',
                            isSelected: _selectedTab == 'Progress',
                            onTap: () {
                              setState(() {
                                _selectedTab = 'Progress';
                              });
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Mark All As Read and Unread Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'UNREAD',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF8A8F98),
                                letterSpacing: 0.5,
                                decoration: TextDecoration.none,
                              ),
                        ),
                        if (_unreadNotifications.isNotEmpty)
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: _markAllAsRead,
                            minimumSize: Size(0, 0),
                            child: Text(
                              'Mark All As Read',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: const Color(0xFF007AFF),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    decoration: TextDecoration.none,
                                  ),
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Loading or Error State
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CupertinoActivityIndicator()),
                      )
                    else if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Column(
                            children: [
                              Text(
                                'Error loading notifications',
                                style: TextStyle(
                                  color: const Color(0xFF8A8F98),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              CupertinoButton(
                                onPressed: _loadNotifications,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      // Unread Notifications
                      if (_unreadNotifications.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No unread notifications',
                              style: TextStyle(
                                color: Color(0xFF8A8F98),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                      else
                        ..._unreadNotifications.map(
                          (notification) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _NotificationCard(
                              notification: notification,
                              nutritionistId: widget.nutritionistId,
                              onTap: () => _handleNotificationTap(notification),
                            ),
                          ),
                        ),

                      if (_readNotifications.isNotEmpty) ...[
                        const SizedBox(height: 24),

                        // Read Section
                        Text(
                          'READ',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF8A8F98),
                                letterSpacing: 0.5,
                                decoration: TextDecoration.none,
                              ),
                        ),

                        const SizedBox(height: 12),

                        // Read Notifications
                        ..._readNotifications.map(
                          (notification) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _NotificationCard(
                              notification: notification,
                              nutritionistId: widget.nutritionistId,
                              onTap: () => _handleNotificationTap(notification),
                            ),
                          ),
                        ),
                      ],
                    ],

                    const SizedBox(height: 20),
                    ],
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

// Notification Data Model
class NotificationData {
  final String id;
  final String type;
  final String title;
  final String content;
  final String timeAgo;
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  bool isRead;
  final int? relatedId;
  final String? relatedType;

  NotificationData({
    required this.id,
    required this.type,
    required this.title,
    required this.content,
    required this.timeAgo,
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.isRead,
    this.relatedId,
    this.relatedType,
  });
}

// Category Tab Widget
class _CategoryTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : const Color(0xFFF4F6F8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF8A8F98),
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}

// Notification Card Widget
class _NotificationCard extends StatelessWidget {
  final NotificationData notification;
  final int nutritionistId;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.notification,
    required this.nutritionistId,
    required this.onTap,
  });

  Widget _buildRichText(BuildContext context, String text, bool isRead) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 13,
      color: isRead ? const Color(0xFF8A8F98) : const Color(0xFF1C1C1E),
      fontWeight: FontWeight.w400,
      height: 1.4,
      decoration: TextDecoration.none,
    );

    final boldStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: isRead ? const Color(0xFF8A8F98) : const Color(0xFF1C1C1E),
      height: 1.4,
      decoration: TextDecoration.none,
    );

    // Check if text contains bold markers
    if (!text.contains('**')) {
      return Text(text, style: baseStyle);
    }

    final List<TextSpan> spans = [];
    final RegExp boldRegex = RegExp(r'\*\*(.*?)\*\*');

    int lastIndex = 0;
    for (final match in boldRegex.allMatches(text)) {
      // Add text before the match
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: text.substring(lastIndex, match.start),
            style: baseStyle,
          ),
        );
      }
      // Add bold text
      spans.add(TextSpan(text: match.group(1), style: boldStyle));
      lastIndex = match.end;
    }
    // Add remaining text
    if (lastIndex < text.length) {
      spans.add(TextSpan(text: text.substring(lastIndex), style: baseStyle));
    }

    return RichText(text: TextSpan(children: spans));
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: notification.isRead
              ? Border.all(
                  color: const Color(0xFFE5E5E5).withValues(alpha: 0.65),
                  width: 0.5,
                )
              : Border.all(
                  color: const Color(0xFFE5E5E5).withValues(alpha: 0.65),
                  width: 0.5,
                ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 20,
              offset: const Offset(0, 4),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: notification.isRead
                    ? notification.backgroundColor.withValues(alpha: 0.5)
                    : notification.backgroundColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                notification.icon,
                color: notification.isRead
                    ? notification.iconColor.withValues(alpha: 0.4)
                    : notification.iconColor.withValues(alpha: 0.8),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    notification.title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: notification.isRead
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: notification.isRead
                          ? const Color(0xFF8A8F98)
                          : const Color(0xFF1C1C1E),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Content with bold text support
                  _buildRichText(
                    context,
                    notification.content,
                    notification.isRead,
                  ),
                  const SizedBox(height: 8),
                  // Timestamp
                  Text(
                    notification.timeAgo,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: const Color(0xFF8A8F98).withValues(alpha: 0.6),
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
            // Blue dot for unread
            if (!notification.isRead)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(left: 8, top: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
