class Redemption {
  final String id;
  final String userId;
  final String rewardId;
  final String code;
  final String createdAt;

  Redemption({
    required this.id,
    required this.userId,
    required this.rewardId,
    required this.code,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'reward_id': rewardId,
      'code': code,
      'created_at': createdAt,
    };
  }

  factory Redemption.fromMap(Map<String, dynamic> map) {
    return Redemption(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      rewardId: map['reward_id'] as String,
      code: map['code'] as String,
      createdAt: map['created_at'] as String,
    );
  }
}