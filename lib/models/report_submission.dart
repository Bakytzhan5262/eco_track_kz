class ReportSubmission {
  final String id;
  final String eventId;
  final String userId;
  final String? beforePhotoPath;
  final String? afterPhotoPath;
  final String comment;
  final String status;
  final String? adminComment;
  final String createdAt;

  ReportSubmission({
    required this.id,
    required this.eventId,
    required this.userId,
    this.beforePhotoPath,
    this.afterPhotoPath,
    required this.comment,
    required this.status,
    this.adminComment,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'event_id': eventId,
      'user_id': userId,
      'before_photo_path': beforePhotoPath,
      'after_photo_path': afterPhotoPath,
      'comment': comment,
      'status': status,
      'admin_comment': adminComment,
      'created_at': createdAt,
    };
  }

  factory ReportSubmission.fromMap(Map<String, dynamic> map) {
    return ReportSubmission(
      id: map['id'] as String,
      eventId: map['event_id'] as String,
      userId: map['user_id'] as String,
      beforePhotoPath: map['before_photo_path'] as String?,
      afterPhotoPath: map['after_photo_path'] as String?,
      comment: map['comment'] as String,
      status: map['status'] as String,
      adminComment: map['admin_comment'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}