class User {
  final String id;
  final String name;
  final String email;
  final String role;
  final int points;
  final String rank;

  final String passwordHash;
  final String passwordSalt;
  final String authProvider;
  final bool isActive;
  final bool emailVerified;
  final String createdAt;
  final String updatedAt;
  final String? lastLoginAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.points,
    required this.rank,
    required this.passwordHash,
    required this.passwordSalt,
    required this.authProvider,
    required this.isActive,
    required this.emailVerified,
    required this.createdAt,
    required this.updatedAt,
    this.lastLoginAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'points': points,
      'rank': rank,
      'password_hash': passwordHash,
      'password_salt': passwordSalt,
      'auth_provider': authProvider,
      'is_active': isActive ? 1 : 0,
      'email_verified': emailVerified ? 1 : 0,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'last_login_at': lastLoginAt,
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      role: (map['role'] ?? 'user').toString(),
      points: map['points'] is int
          ? map['points'] as int
          : int.tryParse('${map['points']}') ?? 0,
      rank: (map['rank'] ?? '').toString(),
      passwordHash: (map['password_hash'] ?? '').toString(),
      passwordSalt: (map['password_salt'] ?? '').toString(),
      authProvider: (map['auth_provider'] ?? 'email').toString(),
      isActive: (map['is_active'] ?? 1) == 1,
      emailVerified: (map['email_verified'] ?? 0) == 1,
      createdAt: (map['created_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
      lastLoginAt: map['last_login_at']?.toString(),
    );
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    int? points,
    String? rank,
    String? passwordHash,
    String? passwordSalt,
    String? authProvider,
    bool? isActive,
    bool? emailVerified,
    String? createdAt,
    String? updatedAt,
    String? lastLoginAt,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      points: points ?? this.points,
      rank: rank ?? this.rank,
      passwordHash: passwordHash ?? this.passwordHash,
      passwordSalt: passwordSalt ?? this.passwordSalt,
      authProvider: authProvider ?? this.authProvider,
      isActive: isActive ?? this.isActive,
      emailVerified: emailVerified ?? this.emailVerified,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }
}