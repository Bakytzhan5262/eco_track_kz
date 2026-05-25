import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import 'database_helper.dart';

class AuthService {
  static const String _currentUserIdKey = 'current_user_id';

  static Future<String?> get currentUserId async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_currentUserIdKey);
  }

  static String generateSalt([int length = 16]) {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();

    return List.generate(
      length,
          (index) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static String hashPassword({
    required String password,
    required String salt,
  }) {
    final bytes = utf8.encode('$salt$password');
    return sha256.convert(bytes).toString();
  }

  static Future<User?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final normalizedEmail = email.trim().toLowerCase();

    final existing = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return null;
    }

    final now = DateTime.now().toIso8601String();
    final userId = 'user_${DateTime.now().millisecondsSinceEpoch}';
    final salt = generateSalt();
    final passwordHash = hashPassword(password: password, salt: salt);

    final user = User(
      id: userId,
      name: name.trim(),
      email: normalizedEmail,
      role: 'user',
      points: 0,
      rank: 'Eco Starter',
      passwordHash: passwordHash,
      passwordSalt: salt,
      authProvider: 'email',
      isActive: true,
      emailVerified: false,
      createdAt: now,
      updatedAt: now,
      lastLoginAt: now,
    );

    await db.insert('users', user.toMap());
    await _saveCurrentUserId(user.id);

    return user;
  }

  static Future<User?> loginByEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final Database db = await DatabaseHelper.instance.database;
    final normalizedEmail = email.trim().toLowerCase();

    final result = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (result.isEmpty) return null;

    final user = User.fromMap(result.first);

    if (!user.isActive) return null;
    if (user.passwordSalt.isEmpty || user.passwordHash.isEmpty) return null;

    final inputHash = hashPassword(
      password: password,
      salt: user.passwordSalt,
    );

    if (inputHash != user.passwordHash) {
      return null;
    }

    final now = DateTime.now().toIso8601String();

    await db.update(
      'users',
      {
        'last_login_at': now,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [user.id],
    );

    await _saveCurrentUserId(user.id);

    final refreshed = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [user.id],
      limit: 1,
    );

    if (refreshed.isEmpty) return user;
    return User.fromMap(refreshed.first);
  }

  static Future<User?> getCurrentUser() async {
    final userId = await currentUserId;
    if (userId == null) return null;

    final Database db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return User.fromMap(result.first);
  }

  static Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) return false;

    final oldHash = hashPassword(
      password: currentPassword,
      salt: currentUser.passwordSalt,
    );

    if (oldHash != currentUser.passwordHash) {
      return false;
    }

    final newSalt = generateSalt();
    final newHash = hashPassword(
      password: newPassword,
      salt: newSalt,
    );

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'users',
      {
        'password_hash': newHash,
        'password_salt': newSalt,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [currentUser.id],
    );

    return true;
  }

  static Future<bool> updateProfile({
    required String name,
  }) async {
    final currentUser = await getCurrentUser();
    if (currentUser == null) return false;

    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    final updatedRows = await db.update(
      'users',
      {
        'name': name.trim(),
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [currentUser.id],
    );

    return updatedRows > 0;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserIdKey);
  }

  static Future<void> _saveCurrentUserId(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentUserIdKey, userId);
  }
}