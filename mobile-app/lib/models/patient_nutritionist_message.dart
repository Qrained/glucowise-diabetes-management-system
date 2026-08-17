class PatientNutritionistMessage {
  final int id;
  final int patientId;
  final int nutritionistId;
  final String senderRole; // 'patient' or 'nutritionist'
  final String messageText;
  final String? attachmentType; // 'image' or 'file'
  final String? attachmentUrl;
  final String? attachmentName;
  final int? attachmentSize;
  final String? attachmentMime;
  final int? attachmentPages;
  final DateTime createdAt;
  final bool isRead;
  final DateTime? readAt;

  const PatientNutritionistMessage({
    required this.id,
    required this.patientId,
    required this.nutritionistId,
    required this.senderRole,
    required this.messageText,
    this.attachmentType,
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentSize,
    this.attachmentMime,
    this.attachmentPages,
    required this.createdAt,
    required this.isRead,
    this.readAt,
  });

  bool get isFromPatient => senderRole == 'patient';
  bool get isFromNutritionist => senderRole == 'nutritionist';

  factory PatientNutritionistMessage.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic raw) {
      if (raw is DateTime) return raw;
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw);
      }
      return null;
    }

    return PatientNutritionistMessage(
      id: json['id'] is int ? json['id'] as int : int.parse('${json['id']}'),
      patientId: json['patient_id'] as int,
      nutritionistId: json['nutritionist_id'] as int,
      senderRole: (json['sender_role'] ?? '').toString(),
      messageText: (json['message_text'] ?? '').toString(),
      attachmentType: json['attachment_type']?.toString(),
      attachmentUrl: json['attachment_url']?.toString(),
      attachmentName: json['attachment_name']?.toString(),
      attachmentSize: json['attachment_size'] as int?,
      attachmentMime: json['attachment_mime']?.toString(),
      attachmentPages: json['attachment_pages'] as int?,
      createdAt: parseDate(json['created_at']) ?? DateTime.now(), // fallback
      isRead:
          (json['is_read'] == 1) ||
          (json['is_read'] == true) ||
          (json['is_read']?.toString() == '1'),
      readAt: parseDate(json['read_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'patient_id': patientId,
      'nutritionist_id': nutritionistId,
      'sender_role': senderRole,
      'message_text': messageText,
      'attachment_type': attachmentType,
      'attachment_url': attachmentUrl,
      'attachment_name': attachmentName,
      'attachment_size': attachmentSize,
      'attachment_mime': attachmentMime,
      'attachment_pages': attachmentPages,
      'created_at': createdAt.toIso8601String(),
      'is_read': isRead ? 1 : 0,
      'read_at': readAt?.toIso8601String(),
    };
  }
}
