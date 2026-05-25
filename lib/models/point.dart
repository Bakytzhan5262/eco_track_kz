class Point {
  final String id;
  final String requestId;
  final String type;
  final String description;
  final double latitude;
  final double longitude;
  final String status;
  final String createdAt;
  final bool isUrgent;

  final String taskScope;
  final String participationMode;
  final String hazardLevel;
  final bool requiresOfficialResponse;

  Point({
    required this.id,
    required this.requestId,
    required this.type,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.createdAt,
    required this.isUrgent,
    required this.taskScope,
    required this.participationMode,
    required this.hazardLevel,
    required this.requiresOfficialResponse,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'request_id': requestId,
      'type': type,
      'description': description,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'created_at': createdAt,
      'is_urgent': isUrgent ? 1 : 0,
      'task_scope': taskScope,
      'participation_mode': participationMode,
      'hazard_level': hazardLevel,
      'requires_official_response': requiresOfficialResponse ? 1 : 0,
    };
  }

  factory Point.fromMap(Map<String, dynamic> map) {
    return Point(
      id: map['id'] as String,
      requestId: map['request_id'] as String,
      type: map['type'] as String,
      description: map['description'] as String,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      status: map['status'] as String,
      createdAt: map['created_at'] as String,
      isUrgent: ((map['is_urgent'] ?? 0) as num).toInt() == 1,
      taskScope: (map['task_scope'] ?? 'individual') as String,
      participationMode: (map['participation_mode'] ?? 'solo') as String,
      hazardLevel: (map['hazard_level'] ?? 'low') as String,
      requiresOfficialResponse:
      ((map['requires_official_response'] ?? 0) as num).toInt() == 1,
    );
  }
}