import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/order_model.dart';

class OrderRepository {
  OrderRepository._();

  static final OrderRepository instance = OrderRepository._();

  Future<int> saveOrder(OrderModel order) async {
    final db = await AppDatabase.instance.database;

    return db.transaction((txn) async {
      final existing = await txn.query(
        'orders',
        columns: ['id'],
        where: 'order_number = ?',
        whereArgs: [order.orderNumber],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        return existing.first['id'] as int;
      }

      return txn.insert(
        'orders',
        order.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
  }

  Future<List<OrderModel>> getAllOrders() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('orders', orderBy: 'id DESC');
    return rows.map(OrderModel.fromMap).toList();
  }

  Future<OrderModel?> getOrderById(int id) async {
    final db = await AppDatabase.instance.database;

    final rows = await db.query(
      'orders',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    return rows.isEmpty ? null : OrderModel.fromMap(rows.first);
  }

  Future<List<OrderModel>> getOrdersByCustomer(int customerId) async {
    final db = await AppDatabase.instance.database;

    final rows = await db.query(
      'orders',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'id DESC',
    );

    return rows.map(OrderModel.fromMap).toList();
  }

  /// Completes payment, deducts recipe stock and awards loyalty points
  /// atomically. If stock is insufficient, the entire transaction rolls back.
  Future<void> completePayment({
    required int orderId,
    required String paymentMethod,
  }) async {
    final db = await AppDatabase.instance.database;

    await db.transaction((txn) async {
      final rows = await txn.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );

      if (rows.isEmpty) {
        throw Exception('Order not found.');
      }

      final order = rows.first;
      final paymentStatus = (order['payment_status'] as String? ?? '')
          .toLowerCase();

      // Prevent duplicate stock deduction and duplicate loyalty points.
      if (paymentStatus == 'paid') {
        return;
      }

      // Deduct stock before marking the order as paid.
      await _deductRecipeStock(
        txn: txn,
        orderId: orderId,
        orderNumber: order['order_number']?.toString() ?? '$orderId',
        itemsJson: order['items']?.toString() ?? '[]',
      );

      await txn.update(
        'orders',
        {'payment_method': paymentMethod, 'payment_status': 'paid'},
        where: 'id = ?',
        whereArgs: [orderId],
      );

      final customerId = order['customer_id'] as int?;
      if (customerId == null) return;

      final customers = await txn.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customerId],
        limit: 1,
      );

      if (customers.isEmpty) return;

      final total = (order['total'] as num).toDouble();
      final points = (total / 10).floor();

      await txn.rawUpdate(
        'UPDATE customers SET total_spent = total_spent + ?, '
        'loyalty_points = loyalty_points + ? WHERE id = ?',
        [total, points, customerId],
      );
    });
  }

  Future<void> _deductRecipeStock({
    required Transaction txn,
    required int orderId,
    required String orderNumber,
    required String itemsJson,
  }) async {
    // Extra protection if this order was already processed for stock.
    final previousDeduction = await txn.query(
      'inventory_deductions',
      columns: ['id'],
      where: 'order_id = ?',
      whereArgs: [orderId],
      limit: 1,
    );

    if (previousDeduction.isNotEmpty) return;

    final decoded = jsonDecode(itemsJson);

    if (decoded is! List) {
      throw const FormatException('Invalid order items format.');
    }

    // Total ingredient requirement for this order.
    // Key = ingredient ID, Value = total quantity required.
    final requiredStock = <int, double>{};

    for (final rawItem in decoded) {
      if (rawItem is! Map) continue;

      final itemName = (rawItem['name'] ?? '').toString().trim();
      if (itemName.isEmpty) continue;

      final quantityValue = rawItem['quantity'] ?? rawItem['qty'] ?? 1;
      final servings = quantityValue is num
          ? quantityValue.toDouble()
          : double.tryParse(quantityValue.toString()) ?? 1;

      if (servings <= 0) {
        throw FormatException('Invalid quantity for $itemName.');
      }

      final recipeRows = await txn.rawQuery(
        '''
        SELECT
          ri.ingredient_id,
          ri.quantity_per_serving
        FROM recipes r
        INNER JOIN recipe_ingredients ri
          ON ri.recipe_id = r.id
        WHERE LOWER(TRIM(r.menu_item_name)) = LOWER(TRIM(?))
        ''',
        [itemName],
      );

      // No recipe means this menu item has no configured stock deduction.
      for (final recipeRow in recipeRows) {
        final ingredientId = recipeRow['ingredient_id'] as int;
        final perServing = (recipeRow['quantity_per_serving'] as num)
            .toDouble();

        requiredStock[ingredientId] =
            (requiredStock[ingredientId] ?? 0) + (perServing * servings);
      }
    }

    // Check every ingredient before changing any stock.
    final stockRows = <int, Map<String, Object?>>{};

    for (final entry in requiredStock.entries) {
      final rows = await txn.query(
        'inventory_items',
        where: 'id = ?',
        whereArgs: [entry.key],
        limit: 1,
      );

      if (rows.isEmpty) {
        throw StateError('A recipe ingredient no longer exists.');
      }

      final ingredient = rows.first;
      final available = (ingredient['current_quantity'] as num).toDouble();

      if (available + 0.000001 < entry.value) {
        final name = ingredient['name']?.toString() ?? 'Ingredient';
        final unit = ingredient['unit']?.toString() ?? '';
        throw StateError(
          'Insufficient stock for $name. '
          'Available: $available $unit, required: ${entry.value} $unit.',
        );
      }

      stockRows[entry.key] = ingredient;
    }

    final now = DateTime.now().toIso8601String();

    // Apply deductions and create stock history entries.
    for (final entry in requiredStock.entries) {
      final ingredientId = entry.key;
      final deduction = entry.value;
      final ingredient = stockRows[ingredientId]!;

      final previous = (ingredient['current_quantity'] as num).toDouble();
      final next = previous - deduction;
      final name = ingredient['name']?.toString() ?? 'Ingredient';

      await txn.update(
        'inventory_items',
        {'current_quantity': next < 0 ? 0 : next, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [ingredientId],
      );

      await txn.insert('stock_history', {
        'ingredient_id': ingredientId,
        'ingredient_name': name,
        'transaction_type': 'SALE',
        'quantity': deduction,
        'previous_quantity': previous,
        'new_quantity': next < 0 ? 0 : next,
        'note': 'Automatic deduction for order #$orderNumber',
        'created_at': now,
      });
    }

    // Unique order_id guarantees one stock deduction record per order.
    await txn.insert('inventory_deductions', {
      'order_id': orderId,
      'created_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<int> updatePayment({
    required int orderId,
    required String paymentMethod,
    required String paymentStatus,
  }) async {
    final normalizedStatus = paymentStatus.toLowerCase();

    // All paid orders must use the same stock-safe payment flow.
    if (normalizedStatus == 'paid') {
      await completePayment(orderId: orderId, paymentMethod: paymentMethod);
      return 1;
    }

    final db = await AppDatabase.instance.database;

    return db.update(
      'orders',
      {'payment_method': paymentMethod, 'payment_status': normalizedStatus},
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<int> updateOrderStatus({
    required int orderId,
    required String status,
  }) async {
    const allowed = ['placed', 'preparing', 'ready', 'completed', 'cancelled'];

    final normalized = status.toLowerCase();

    if (!allowed.contains(normalized)) {
      throw ArgumentError('Invalid order status: $status');
    }

    final db = await AppDatabase.instance.database;

    return db.update(
      'orders',
      {'order_status': normalized},
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<List<OrderModel>> getKitchenOrders() async {
    final db = await AppDatabase.instance.database;

    final rows = await db.query(
      'orders',
      where: 'order_status IN (?, ?, ?)',
      whereArgs: ['placed', 'preparing', 'ready'],
      orderBy: 'id DESC',
    );

    return rows.map(OrderModel.fromMap).toList();
  }
}
