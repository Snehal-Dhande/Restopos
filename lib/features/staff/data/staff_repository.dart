import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';

class StaffMember {
  final int? id;
  final String name;
  final String phone;
  final String role;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  const StaffMember({
    this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory StaffMember.fromMap(Map<String, Object?> map) => StaffMember(
    id: map['id'] as int?,
    name: map['name'] as String? ?? '',
    phone: map['phone'] as String? ?? '',
    role: map['role'] as String? ?? 'Cashier',
    isActive: (map['is_active'] as int? ?? 1) == 1,
    createdAt: map['created_at'] as String? ?? '',
    updatedAt: map['updated_at'] as String? ?? '',
  );

  Map<String, Object?> toMap() => {
    'name': name.trim(),
    'phone': phone.trim(),
    'role': role,
    'is_active': isActive ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}

class StaffRepository {
  StaffRepository._();
  static final StaffRepository instance = StaffRepository._();

  Future<List<StaffMember>> getAllStaff() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('staff', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(StaffMember.fromMap).toList();
  }

  Future<int> saveStaff(StaffMember staff) async {
    final db = await AppDatabase.instance.database;
    if (staff.id == null) {
      return db.insert(
        'staff',
        staff.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
    await db.update(
      'staff',
      staff.toMap(),
      where: 'id = ?',
      whereArgs: [staff.id],
    );
    return staff.id!;
  }

  Future<void> setActive(int id, bool active) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'staff',
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await db.update(
      'auth_accounts',
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'staff_id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteStaff(int id) async {
    final db = await AppDatabase.instance.database;
    await db.delete('staff', where: 'id = ?', whereArgs: [id]);
  }
}
