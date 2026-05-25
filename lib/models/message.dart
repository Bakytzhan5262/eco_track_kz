class Message {
  final String id;
  final String eventId;
  final String userId;
  final String text;
  final String createdAt;

  Message({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.text,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'event_id': eventId,
      'user_id': userId,
      'text': text,
      'created_at': createdAt,
    };
  }

  factory Message.fromMap(Map<String, dynamic> map) {
    return Message(
      id: map['id'] as String,
      eventId: map['event_id'] as String,
      userId: map['user_id'] as String,
      text: map['text'] as String,
      createdAt: map['created_at'] as String,
    );
  }
}