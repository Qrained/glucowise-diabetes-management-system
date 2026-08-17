import 'package:flutter/foundation.dart';

class PatientModel {
  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? profileImage;
  final String? healthCondition;
  final String? healthGoal;
  final double? currentWeight;
  final double? targetWeight;
  final double? height;
  final String? dateOfBirth;
  final String? gender;
  final String? lastLogDate;
  final int todayLogsCount;
  final String status;
  final String statusColor;
  final String timeAgo;
  final int? requestId;
  final String? requestStatus; // 'pending', 'approved', null

  PatientModel({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.profileImage,
    this.healthCondition,
    this.healthGoal,
    this.currentWeight,
    this.targetWeight,
    this.height,
    this.dateOfBirth,
    this.gender,
    this.lastLogDate,
    this.todayLogsCount = 0,
    required this.status,
    required this.statusColor,
    required this.timeAgo,
    this.requestId,
    this.requestStatus,
  });

  factory PatientModel.fromJson(Map<String, dynamic> json) {
    // Debug: Log profile image data
    final profileImage = json['profileImage'] as String? ?? json['profile_image'] as String?;
    if (profileImage != null && profileImage.isNotEmpty) {
      debugPrint('PatientModel: Patient ${json['name']} has profileImage: "$profileImage"');
    } else {
      debugPrint('PatientModel: Patient ${json['name']} has NO profileImage (null or empty)');
    }
    
    // Helper function to safely parse numbers from strings or nums
    double? parseDouble(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }
    
    return PatientModel(
      id: (json['id'] is int) ? json['id'] as int : int.tryParse(json['id'].toString()) ?? 0,
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      phone: json['phone'] as String?,
      // Backend returns camelCase: profileImage, but also check snake_case for compatibility
      profileImage: profileImage,
      healthCondition: json['healthCondition'] as String? ?? json['health_condition'] as String?,
      // Backend returns camelCase: healthGoal
      healthGoal: json['healthGoal'] as String? ?? json['health_goal'] as String?,
      currentWeight: parseDouble(json['currentWeight'] ?? json['current_weight']),
      targetWeight: parseDouble(json['targetWeight'] ?? json['target_weight']),
      height: parseDouble(json['height']),
      dateOfBirth: json['dateOfBirth'] as String? ?? json['date_of_birth'] as String?,
      gender: json['gender'] as String?,
      // Backend returns camelCase: lastLogDate, but also check snake_case
      lastLogDate: json['lastLogDate'] as String? ?? json['last_log_date'] as String?,
      // Backend returns camelCase: todayLogsCount
      todayLogsCount: json['todayLogsCount'] as int? ?? json['today_logs_count'] as int? ?? 0,
      status: json['status'] as String? ?? 'Active',
      statusColor: json['statusColor'] as String? ?? '#2DAA60',
      timeAgo: json['timeAgo'] as String? ?? 'No recent activity',
      requestId: json['requestId'] as int?,
      requestStatus: json['requestStatus'] as String?,
    );
  }
}

