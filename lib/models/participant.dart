class Participant {
  final String id;
  final String eventId;
  final String userId;
  final String joinedAt;


  final String role;
  final String status;
  final int earnedPoints;

  Participant({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.joinedAt,
    required this.role,
    required this.status,
    required this.earnedPoints,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'event_id': eventId,
      'user_id': userId,
      'joined_at': joinedAt,
      'role': role,
      'status': status,
      'earned_points': earnedPoints,
    };
  }

  factory Participant.fromMap(Map<String, dynamic> map) {
    return Participant(
      id: map['id'] as String,
      eventId: map['event_id'] as String,
      userId: map['user_id'] as String,
      joinedAt: map['joined_at'] as String,
      role: (map['role'] ?? 'participant') as String,
      status: (map['status'] ?? 'joined') as String,
      earnedPoints: ((map['earned_points'] ?? 0) as num).toInt(),
    );
  }
}