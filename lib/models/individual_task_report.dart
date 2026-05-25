class IndividualTaskReport {
  final String id;
  final String assignmentId;
  final String pointId;
  final String userId;
  final String? photoPath;
  final String comment;
  final String status;
  final String? adminComment;
  final String createdAt;

  IndividualTaskReport({
    required this.id,
    required this.assignmentId,
    required this.pointId,
    required this.userId,
    this.photoPath,
    required this.comment,
    required this.status,
    this.adminComment,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'assignment_id': assignmentId,
      'point_id': pointId,
      'user_id': userId,
      'photo_path': photoPath,
      'comment': comment,
      'status': status,
      'admin_comment': adminComment,
      'created_at': createdAt,
    };
  }

  factory IndividualTaskReport.fromMap(Map<String, dynamic> map) {
    return IndividualTaskReport(
      id: map['id'] as String,
      assignmentId: map['assignment_id'] as String,
      pointId: map['point_id'] as String,
      userId: map['user_id'] as String,
      photoPath: map['photo_path'] as String?,
      comment: map['comment'] as String,
      status: map['status'] as String,
      adminComment: map['admin_comment'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}