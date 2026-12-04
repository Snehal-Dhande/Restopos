import 'package:flutter/foundation.dart';

import 'app_database.dart';

Future<void> testDatabaseConnection() async {
  final db = await AppDatabase.instance.database;

  final result = await db.rawQuery(
    'SELECT name FROM sqlite_master WHERE type = ?',
    ['table'],
  );

  debugPrint('RestoPOS Database Connected!');
  debugPrint('Tables: $result');
}
