import '../../../data/database/app_database.dart';

import 'package:sqflite/sqflite.dart';

class RestaurantSettings {
  final String restaurantName, address, phone, gstStatus, gstin;
  final double taxRate;
  const RestaurantSettings({
    required this.restaurantName,
    required this.address,
    required this.phone,
    required this.gstStatus,
    required this.gstin,
    required this.taxRate,
  });

  factory RestaurantSettings.fromMap(Map<String, Object?> map) =>
      RestaurantSettings(
        restaurantName: map['restaurant_name'] as String? ?? 'GARAVA',
        address: map['address'] as String? ?? 'Shikrapur, Pune, Maharashtra',
        phone: map['phone'] as String? ?? '',
        gstStatus: map['gst_status'] as String? ?? 'Not Confirmed',
        gstin: map['gstin'] as String? ?? '',
        taxRate: (map['tax_rate'] as num?)?.toDouble() ?? 5.0,
      );

  Map<String, Object?> toMap() => {
    'id': 1,
    'restaurant_name': restaurantName.trim(),
    'address': address.trim(),
    'phone': phone.trim(),
    'gst_status': gstStatus,
    'gstin': gstStatus == 'Registered' ? gstin.trim() : '',
    'tax_rate': taxRate,
  };
}

class RestaurantSettingsRepository {
  RestaurantSettingsRepository._();
  static final instance = RestaurantSettingsRepository._();

  Future<RestaurantSettings> getSettings() async {
    final db = await AppDatabase.instance.database;
    var rows = await db.query(
      'restaurant_settings',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) {
      await db.insert('restaurant_settings', {
        'id': 1,
        'restaurant_name': 'GARAVA',
        'address': 'Shikrapur, Pune, Maharashtra',
        'phone': '',
        'gst_status': 'Not Confirmed',
        'gstin': '',
        'tax_rate': 5.0,
      });
      rows = await db.query(
        'restaurant_settings',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );
    }
    return RestaurantSettings.fromMap(rows.first);
  }

  Future<void> saveSettings(RestaurantSettings settings) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'restaurant_settings',
      settings.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
