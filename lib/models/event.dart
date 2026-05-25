class Event {
  final String id;
  final String pointId;
  final String title;
  final String description;
  final String eventType;
  final String createdBy;
  final String eventDate;
  final String status;

  final String accessType;
  final bool organizationRequired;


  final int maxParticipants;
  final int rewardPoints;
  final int leaderRewardPoints;
  final String? leaderUserId;
  final int durationMinutes;
  final String? beforePhotoPath;
  final String? afterPhotoPath;

  Event({
    required this.id,
    required this.pointId,
    required this.title,
    required this.description,
    required this.eventType,
    required this.createdBy,
    required this.eventDate,
    required this.status,
    required this.accessType,
    required this.organizationRequired,
    required this.maxParticipants,
    required this.rewardPoints,
    required this.leaderRewardPoints,
    this.leaderUserId,
    required this.durationMinutes,
    this.beforePhotoPath,
    this.afterPhotoPath,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'point_id': pointId,
      'title': title,
      'description': description,
      'event_type': eventType,
      'created_by': createdBy,
      'event_date': eventDate,
      'status': status,
      'access_type': accessType,
      'organization_required': organizationRequired ? 1 : 0,
      'max_participants': maxParticipants,
      'reward_points': rewardPoints,
      'leader_reward_points': leaderRewardPoints,
      'leader_user_id': leaderUserId,
      'duration_minutes': durationMinutes,
      'before_photo_path': beforePhotoPath,
      'after_photo_path': afterPhotoPath,
    };
  }

  factory Event.fromMap(Map<String, dynamic> map) {
    return Event(
      id: map['id'] as String,
      pointId: map['point_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      eventType: map['event_type'] as String,
      createdBy: map['created_by'] as String,
      eventDate: map['event_date'] as String,
      status: map['status'] as String,
      accessType: (map['access_type'] ?? 'public') as String,
      organizationRequired:
      ((map['organization_required'] ?? 0) as num).toInt() == 1,
      maxParticipants: ((map['max_participants'] ?? 10) as num).toInt(),
      rewardPoints: ((map['reward_points'] ?? 25) as num).toInt(),
      leaderRewardPoints:
      ((map['leader_reward_points'] ?? 40) as num).toInt(),
      leaderUserId: map['leader_user_id'] as String?,
      durationMinutes: ((map['duration_minutes'] ?? 120) as num).toInt(),
      beforePhotoPath: map['before_photo_path'] as String?,
      afterPhotoPath: map['after_photo_path'] as String?,
    );
  }
}