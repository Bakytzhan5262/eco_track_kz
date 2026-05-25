import 'package:sqflite/sqflite.dart';

import 'auth_service.dart';
import 'database_helper.dart';

class SeedService {
  static Future<void> seedDemoData() async {
    final Database db = await DatabaseHelper.instance.database;

    final usersCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM users'),
    );

    final now = DateTime.now().toIso8601String();

    if ((usersCount ?? 0) == 0) {
      final userSalt = AuthService.generateSalt();
      final adminSalt = AuthService.generateSalt();

      await db.insert('users', {
        'id': 'user_001',
        'name': 'Bakytzhan',
        'email': 'user@ecotrack.kz',
        'role': 'user',
        'points': 120,
        'rank': 'Eco Starter',
        'password_hash': AuthService.hashPassword(
          password: '123456',
          salt: userSalt,
        ),
        'password_salt': userSalt,
        'auth_provider': 'email',
        'is_active': 1,
        'email_verified': 1,
        'created_at': now,
        'updated_at': now,
        'last_login_at': null,
      });

      await db.insert('users', {
        'id': 'admin_001',
        'name': 'Admin',
        'email': 'admin@ecotrack.kz',
        'role': 'admin',
        'points': 0,
        'rank': 'Moderator',
        'password_hash': AuthService.hashPassword(
          password: 'admin123',
          salt: adminSalt,
        ),
        'password_salt': adminSalt,
        'auth_provider': 'email',
        'is_active': 1,
        'email_verified': 1,
        'created_at': now,
        'updated_at': now,
        'last_login_at': null,
      });

      await db.insert('rewards', {
        'id': 'reward_001',
        'title': 'Скидка на экотовары',
        'description': 'Купон на скидку 10%',
        'cost': 100,
        'stock': 20,
      });

      await db.insert('rewards', {
        'id': 'reward_002',
        'title': 'Эко-сумка',
        'description': 'Подарочная эко-сумка',
        'cost': 250,
        'stock': 10,
      });

      await db.insert('point_requests', {
        'id': 'request_001',
        'user_id': 'user_001',
        'type': 'Мусор',
        'description': 'Скопление мусора возле дороги',
        'latitude': 43.238949,
        'longitude': 76.889709,
        'photo_path': null,
        'before_photo_path': null,
        'after_photo_path': null,
        'preferred_solution': 'group',
        'severity': 'medium',
        'submitted_for_review_at': now,
        'reviewed_at': now,
        'event_id': null,
        'resolved_by_user_id': null,
        'status': 'approved',
        'admin_comment': 'Подтверждено',
        'created_at': now,
        'is_urgent': 0,
        'task_scope': 'group',
        'participation_mode': 'team',
        'hazard_level': 'low',
        'requires_official_response': 0,
        'priority': 'medium',
        'assigned_department': 'none',
        'service_status': 'none',
      });

      await db.insert('points', {
        'id': 'point_001',
        'request_id': 'request_001',
        'type': 'Мусор',
        'description': 'Скопление мусора возле дороги',
        'latitude': 43.238949,
        'longitude': 76.889709,
        'status': 'active',
        'created_at': now,
        'is_urgent': 0,
        'task_scope': 'group',
        'participation_mode': 'team',
        'hazard_level': 'low',
        'requires_official_response': 0,
      });

      await db.insert('events', {
        'id': 'event_001',
        'point_id': 'point_001',
        'title': 'Субботник на точке',
        'description': 'Очистка территории возле дороги',
        'event_type': 'subbotnik',
        'created_by': 'admin_001',
        'event_date': DateTime.now()
            .add(const Duration(days: 3))
            .toIso8601String(),
        'status': 'open',
        'access_type': 'public',
        'organization_required': 0,
        'max_participants': 10,
        'reward_points': 25,
        'leader_reward_points': 40,
        'leader_user_id': null,
        'duration_minutes': 120,
        'before_photo_path': null,
        'after_photo_path': null,
      });
    } else {
      await _ensureDemoUserPasswords(db);
    }
  }

  static Future<void> _ensureDemoUserPasswords(Database db) async {
    await _ensurePasswordForUser(
      db: db,
      email: 'user@ecotrack.kz',
      password: '123456',
    );

    await _ensurePasswordForUser(
      db: db,
      email: 'admin@ecotrack.kz',
      password: 'admin123',
    );
  }

  static Future<void> _ensurePasswordForUser({
    required Database db,
    required String email,
    required String password,
  }) async {
    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );

    if (result.isEmpty) return;

    final user = result.first;
    final currentHash = (user['password_hash'] ?? '').toString();
    final currentSalt = (user['password_salt'] ?? '').toString();
    final now = DateTime.now().toIso8601String();

    if (currentHash.isNotEmpty && currentSalt.isNotEmpty) {
      return;
    }

    final salt = AuthService.generateSalt();
    final hash = AuthService.hashPassword(password: password, salt: salt);

    await db.update(
      'users',
      {
        'password_hash': hash,
        'password_salt': salt,
        'auth_provider': 'email',
        'is_active': 1,
        'updated_at': now,
      },
      where: 'email = ?',
      whereArgs: [email],
    );
  }
}