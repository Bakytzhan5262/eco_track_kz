class PointRequest {
  final String id;
  final String userId;
  final String type;
  final String description;
  final double latitude;
  final double longitude;


  final String? photoPath;


  final String? beforePhotoPath;
  final String? afterPhotoPath;
  final String preferredSolution;
  final String severity;
  final String? submittedForReviewAt;
  final String? reviewedAt;
  final String? eventId;
  final String? resolvedByUserId;

  final String status;
  final String? adminComment;
  final String createdAt;


  final bool isUrgent;
  final String taskScope;
  final String participationMode;
  final String hazardLevel;
  final bool requiresOfficialResponse;

  final String priority;
  final String assignedDepartment;
  final String serviceStatus;

  PointRequest({
    required this.id,
    required this.userId,
    required this.type,
    required this.description,
    required this.latitude,
    required this.longitude,
    this.photoPath,
    this.beforePhotoPath,
    this.afterPhotoPath,
    required this.preferredSolution,
    required this.severity,
    this.submittedForReviewAt,
    this.reviewedAt,
    this.eventId,
    this.resolvedByUserId,
    required this.status,
    this.adminComment,
    required this.createdAt,
    required this.isUrgent,
    required this.taskScope,
    required this.participationMode,
    required this.hazardLevel,
    required this.requiresOfficialResponse,
    required this.priority,
    required this.assignedDepartment,
    required this.serviceStatus,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'type': type,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'photo_path': photoPath,
      'before_photo_path': beforePhotoPath,
      'after_photo_path': afterPhotoPath,
      'preferred_solution': preferredSolution,
      'severity': severity,
      'submitted_for_review_at': submittedForReviewAt,
      'reviewed_at': reviewedAt,
      'event_id': eventId,
      'resolved_by_user_id': resolvedByUserId,
      'status': status,
      'admin_comment': adminComment,
      'created_at': createdAt,
      'is_urgent': isUrgent ? 1 : 0,
      'task_scope': taskScope,
      'participation_mode': participationMode,
      'hazard_level': hazardLevel,
      'requires_official_response': requiresOfficialResponse ? 1 : 0,
      'priority': priority,
      'assigned_department': assignedDepartment,
      'service_status': serviceStatus,
    };
  }

  factory PointRequest.fromMap(Map<String, dynamic> map) {
    final String? legacyPhotoPath = map['photo_path'] as String?;
    final String? mappedBeforePhoto =
        map['before_photo_path'] as String? ?? legacyPhotoPath;

    return PointRequest(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      type: map['type'] as String,
      description: map['description'] as String,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      photoPath: legacyPhotoPath,
      beforePhotoPath: mappedBeforePhoto,
      afterPhotoPath: map['after_photo_path'] as String?,
      preferredSolution: (map['preferred_solution'] ??
          _preferredSolutionFromLegacy(
            taskScope: (map['task_scope'] ?? 'individual') as String,
            requiresOfficialResponse:
            ((map['requires_official_response'] ?? 0) as num).toInt() ==
                1,
          )) as String,
      severity: (map['severity'] ??
          _severityFromLegacy(
            hazardLevel: (map['hazard_level'] ?? 'low') as String,
            isUrgent: ((map['is_urgent'] ?? 0) as num).toInt() == 1,
          )) as String,
      submittedForReviewAt: map['submitted_for_review_at'] as String?,
      reviewedAt: map['reviewed_at'] as String?,
      eventId: map['event_id'] as String?,
      resolvedByUserId: map['resolved_by_user_id'] as String?,
      status: (map['status'] ?? 'created') as String,
      adminComment: map['admin_comment'] as String?,
      createdAt: map['created_at'] as String,
      isUrgent: ((map['is_urgent'] ?? 0) as num).toInt() == 1,
      taskScope: (map['task_scope'] ?? 'individual') as String,
      participationMode: (map['participation_mode'] ?? 'solo') as String,
      hazardLevel: (map['hazard_level'] ?? 'low') as String,
      requiresOfficialResponse:
      ((map['requires_official_response'] ?? 0) as num).toInt() == 1,
      priority: (map['priority'] ?? 'low') as String,
      assignedDepartment: (map['assigned_department'] ?? 'none') as String,
      serviceStatus: (map['service_status'] ?? 'none') as String,
    );
  }

  static String _preferredSolutionFromLegacy({
    required String taskScope,
    required bool requiresOfficialResponse,
  }) {
    if (requiresOfficialResponse || taskScope == 'service') return 'service';
    if (taskScope == 'group') return 'group';
    return 'self';
  }

  static String _severityFromLegacy({
    required String hazardLevel,
    required bool isUrgent,
  }) {
    if (hazardLevel == 'high') return 'critical';
    if (hazardLevel == 'medium') return 'large';
    if (isUrgent) return 'medium';
    return 'small';
  }
}