import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';

class AuthUser {
  final int id;
  final int? staffId;
  final String fullName;
  final String email;
  final String role;

  const AuthUser({
    required this.id,
    required this.staffId,
    required this.fullName,
    required this.email,
    required this.role,
  });

  factory AuthUser.fromMap(Map<String, Object?> map) => AuthUser(
    id: map['id'] as int,
    staffId: map['staff_id'] as int?,
    fullName: map['full_name'] as String,
    email: map['email'] as String,
    role: map['role'] as String,
  );
}

class AuthSession {
  AuthSession._();
  static final AuthSession instance = AuthSession._();
  AuthUser? currentUser;
  void clear() => currentUser = null;
}

class AuthRepository {
  AuthRepository._();
  static final AuthRepository instance = AuthRepository._();

  static const int _iterations = 60000;

  Future<bool> hasAnyAccount() async {
    final db = await AppDatabase.instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM auth_accounts',
    );
    return ((result.first['count'] as int?) ?? 0) > 0;
  }

  Future<void> createInitialAdmin({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final db = await AppDatabase.instance.database;
    if (await hasAnyAccount()) {
      throw Exception('An admin account has already been created.');
    }
    final credentials = await _hashPassword(password);
    final now = DateTime.now().toIso8601String();
    await db.insert('auth_accounts', {
      'staff_id': null,
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'password_salt': credentials.$1,
      'password_hash': credentials.$2,
      'role': 'Admin',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<void> createStaffAccount({
    required int staffId,
    required String fullName,
    required String email,
    required String password,
    required String role,
    bool active = true,
  }) async {
    final db = await AppDatabase.instance.database;
    final credentials = await _hashPassword(password);
    final now = DateTime.now().toIso8601String();
    await db.insert('auth_accounts', {
      'staff_id': staffId,
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'password_salt': credentials.$1,
      'password_hash': credentials.$2,
      'role': role,
      'is_active': active ? 1 : 0,
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<void> updateStaffAccount({
    required int staffId,
    required String fullName,
    required String email,
    required String role,
    required bool active,
    String? newPassword,
  }) async {
    final db = await AppDatabase.instance.database;
    final values = <String, Object?>{
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'role': role,
      'is_active': active ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (newPassword != null && newPassword.isNotEmpty) {
      final credentials = await _hashPassword(newPassword);
      values['password_salt'] = credentials.$1;
      values['password_hash'] = credentials.$2;
    }
    await db.update(
      'auth_accounts',
      values,
      where: 'staff_id = ?',
      whereArgs: [staffId],
    );
  }

  Future<void> deleteStaffAccount(int staffId) async {
    final db = await AppDatabase.instance.database;
    await db.delete(
      'auth_accounts',
      where: 'staff_id = ?',
      whereArgs: [staffId],
    );
  }

  Future<AuthUser?> login(String email, String password) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'auth_accounts',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    if ((row['is_active'] as int? ?? 0) != 1) {
      throw Exception('This account is inactive. Contact Admin.');
    }
    final computed = await _pbkdf2(password, row['password_salt'] as String);
    if (computed != row['password_hash']) return null;
    final user = AuthUser.fromMap(row);
    AuthSession.instance.currentUser = user;
    return user;
  }

  Future<Map<String, Object?>?> getStaffAccount(int staffId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'auth_accounts',
      where: 'staff_id = ?',
      whereArgs: [staffId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<bool> hasAccountForStaff(int staffId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'auth_accounts',
      columns: ['id'],
      where: 'staff_id = ?',
      whereArgs: [staffId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<String> _pbkdf2(String password, String salt) async {
    final key = utf8.encode(password);
    final saltBytes = base64.decode(salt);
    final hmac = Hmac(sha256, key);
    final block = <int>[...saltBytes, 0, 0, 0, 1];
    var u = hmac.convert(block).bytes;
    final result = List<int>.from(u);
    for (var i = 1; i < _iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
      if (i % 2000 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return base64.encode(result);
  }

  Future<(String, String)> _hashPassword(String password) async {
    final random = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));
    final salt = base64.encode(saltBytes);
    return (salt, await _pbkdf2(password, salt));
  }
}
