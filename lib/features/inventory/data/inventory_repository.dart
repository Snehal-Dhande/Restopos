import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';
import '../domain/ingredient_model.dart';

class InventoryRepository {
  InventoryRepository._();
  static final InventoryRepository instance = InventoryRepository._();

  Future<Database> get _db async => AppDatabase.instance.database;

  Future<List<IngredientModel>> getAllIngredients({String search = ''}) async {
    final db = await _db;
    final rows = await db.query(
      'inventory_items',
      where: search.trim().isEmpty ? null : 'name LIKE ? OR category LIKE ?',
      whereArgs: search.trim().isEmpty
          ? null
          : ['%${search.trim()}%', '%${search.trim()}%'],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(IngredientModel.fromMap).toList();
  }

  Future<IngredientModel?> getIngredientById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'inventory_items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : IngredientModel.fromMap(rows.first);
  }

  Future<int> addIngredient(IngredientModel ingredient) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      final id = await txn.insert('inventory_items', {
        'name': ingredient.name.trim(),
        'category': ingredient.category,
        'unit': ingredient.unit,
        'current_quantity': ingredient.currentQuantity,
        'minimum_quantity': ingredient.minimumQuantity,
        'unit_cost': ingredient.unitCost,
        'created_at': now,
        'updated_at': now,
      });
      if (ingredient.currentQuantity > 0) {
        await txn.insert('stock_history', {
          'ingredient_id': id,
          'ingredient_name': ingredient.name.trim(),
          'transaction_type': 'OPENING',
          'quantity': ingredient.currentQuantity,
          'previous_quantity': 0,
          'new_quantity': ingredient.currentQuantity,
          'note': 'Opening stock',
          'created_at': now,
        });
      }
      return id;
    });
  }

  Future<int> updateIngredient(IngredientModel ingredient) async {
    if (ingredient.id == null) throw ArgumentError('Ingredient ID is required');
    final db = await _db;
    return db.update(
      'inventory_items',
      {
        'name': ingredient.name.trim(),
        'category': ingredient.category,
        'unit': ingredient.unit,
        'minimum_quantity': ingredient.minimumQuantity,
        'unit_cost': ingredient.unitCost,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [ingredient.id],
    );
  }

  Future<void> deleteIngredient(int id) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        'stock_history',
        where: 'ingredient_id = ?',
        whereArgs: [id],
      );
      await txn.delete('inventory_items', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> adjustStock({
    required int ingredientId,
    required double quantity,
    required bool add,
    String note = '',
  }) async {
    if (quantity <= 0) {
      throw ArgumentError('Quantity must be greater than zero');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'inventory_items',
        where: 'id = ?',
        whereArgs: [ingredientId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Ingredient not found');
      final row = rows.first;
      final previous = (row['current_quantity'] as num).toDouble();
      final next = add ? previous + quantity : previous - quantity;
      if (next < 0) {
        throw StateError('Insufficient stock. Available: $previous');
      }
      final name = row['name']?.toString() ?? 'Ingredient';
      final now = DateTime.now().toIso8601String();

      await txn.update(
        'inventory_items',
        {'current_quantity': next, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [ingredientId],
      );
      await txn.insert('stock_history', {
        'ingredient_id': ingredientId,
        'ingredient_name': name,
        'transaction_type': add ? 'ADD' : 'REMOVE',
        'quantity': quantity,
        'previous_quantity': previous,
        'new_quantity': next,
        'note': note.trim(),
        'created_at': now,
      });
    });
  }

  Future<List<Map<String, Object?>>> getStockHistory({
    int? ingredientId,
  }) async {
    final db = await _db;
    return db.query(
      'stock_history',
      where: ingredientId == null ? null : 'ingredient_id = ?',
      whereArgs: ingredientId == null ? null : [ingredientId],
      orderBy: 'created_at DESC, id DESC',
    );
  }

  Future<Map<String, int>> getInventoryCounts() async {
    final db = await _db;
    final total =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM inventory_items'),
        ) ??
        0;
    final low =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM inventory_items WHERE current_quantity > 0 AND current_quantity <= minimum_quantity',
          ),
        ) ??
        0;
    final out =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM inventory_items WHERE current_quantity <= 0',
          ),
        ) ??
        0;
    return {'total': total, 'low': low, 'out': out};
  }
}
