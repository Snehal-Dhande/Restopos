import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';

class ReportData {
  final int orderCount;
  final double revenue;
  final double averageOrderValue;
  final double estimatedIngredientCost;
  final double estimatedGrossProfit;
  final double inventoryValue;
  final int lowStockCount;
  final int outOfStockCount;
  final Map<String, double> paymentBreakdown;
  final Map<String, int> bestSellingItems;
  final List<double> dailyRevenue;
  final List<String> dailyLabels;

  const ReportData({
    required this.orderCount,
    required this.revenue,
    required this.averageOrderValue,
    required this.estimatedIngredientCost,
    required this.estimatedGrossProfit,
    required this.inventoryValue,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.paymentBreakdown,
    required this.bestSellingItems,
    required this.dailyRevenue,
    required this.dailyLabels,
  });
}

class ReportRepository {
  ReportRepository._();

  static final ReportRepository instance = ReportRepository._();

  Future<ReportData> getReport({int days = 7}) async {
    final Database db = await AppDatabase.instance.database;

    final now = DateTime.now();

    final startDate = days <= 0
        ? DateTime(2000)
        : DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: days - 1));

    // Fetch paid orders only.
    final orderRows = await db.query(
      'orders',
      where: "LOWER(payment_status) = ?",
      whereArgs: ['paid'],
      orderBy: 'created_at ASC',
    );

    int orderCount = 0;
    double revenue = 0;
    double ingredientCost = 0;

    final Map<String, double> payments = {};
    final Map<String, int> bestSellers = {};
    final Map<String, double> daily = {};

    // Cache recipe costs to avoid querying the same recipe repeatedly.
    final Map<String, double> recipeCostCache = {};

    for (final row in orderRows) {
      final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '');

      if (createdAt == null || createdAt.isBefore(startDate)) {
        continue;
      }

      orderCount++;

      final orderTotal = (row['total'] as num?)?.toDouble() ?? 0.0;

      revenue += orderTotal;

      // Payment method breakdown.
      final paymentMethod = row['payment_method']?.toString().trim();

      final method = paymentMethod == null || paymentMethod.isEmpty
          ? 'Other'
          : paymentMethod;

      payments[method] = (payments[method] ?? 0.0) + orderTotal;

      // Daily revenue.
      final dayKey =
          '${createdAt.day.toString().padLeft(2, '0')}/'
          '${createdAt.month.toString().padLeft(2, '0')}';

      daily[dayKey] = (daily[dayKey] ?? 0.0) + orderTotal;

      // Decode order items.
      dynamic decodedItems;

      try {
        decodedItems = jsonDecode(row['items']?.toString() ?? '[]');
      } catch (_) {
        decodedItems = const [];
      }

      if (decodedItems is! List) continue;

      for (final rawItem in decodedItems) {
        if (rawItem is! Map) continue;

        final name = rawItem['name']?.toString().trim() ?? '';

        if (name.isEmpty) continue;

        final quantityValue = rawItem['quantity'] ?? rawItem['qty'] ?? 1;

        final quantity = quantityValue is num
            ? quantityValue.toInt()
            : int.tryParse(quantityValue.toString()) ?? 1;

        if (quantity <= 0) continue;

        // Best-selling dishes.
        bestSellers[name] = (bestSellers[name] ?? 0) + quantity;

        // Recipe ingredient cost.
        final normalizedName = name.toLowerCase();

        double? costPerServing = recipeCostCache[normalizedName];

        if (costPerServing == null) {
          final recipeRows = await db.rawQuery(
            '''
            SELECT
              ri.quantity_per_serving,
              i.unit_cost
            FROM recipes r
            INNER JOIN recipe_ingredients ri
              ON ri.recipe_id = r.id
            INNER JOIN inventory_items i
              ON i.id = ri.ingredient_id
            WHERE LOWER(TRIM(r.menu_item_name)) =
                  LOWER(TRIM(?))
            ''',
            [name],
          );

          double calculatedCost = 0;

          for (final ingredient in recipeRows) {
            final perServing =
                (ingredient['quantity_per_serving'] as num?)?.toDouble() ?? 0;

            final unitCost = (ingredient['unit_cost'] as num?)?.toDouble() ?? 0;

            calculatedCost += perServing * unitCost;
          }

          costPerServing = calculatedCost;
          recipeCostCache[normalizedName] = costPerServing;
        }

        ingredientCost += costPerServing * quantity;
      }
    }

    // Inventory value and stock counts.
    final inventoryRows = await db.rawQuery('''
      SELECT
        COALESCE(
          SUM(current_quantity * unit_cost), 0
        ) AS inventory_value,

        COALESCE(
          SUM(
            CASE
              WHEN current_quantity > 0
               AND current_quantity <= minimum_quantity
              THEN 1
              ELSE 0
            END
          ), 0
        ) AS low_count,

        COALESCE(
          SUM(
            CASE
              WHEN current_quantity <= 0
              THEN 1
              ELSE 0
            END
          ), 0
        ) AS out_count

      FROM inventory_items
    ''');

    final inventory = inventoryRows.first;

    final inventoryValue =
        (inventory['inventory_value'] as num?)?.toDouble() ?? 0;

    final lowStockCount = (inventory['low_count'] as num?)?.toInt() ?? 0;

    final outOfStockCount = (inventory['out_count'] as num?)?.toInt() ?? 0;

    // Prepare the last seven days for the revenue chart.
    final labels = <String>[];
    final values = <double>[];

    final chartDays = days <= 0 ? 7 : days.clamp(1, 7);

    for (var i = chartDays - 1; i >= 0; i--) {
      final date = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: i));

      final key =
          '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}';

      labels.add(key);
      values.add(daily[key] ?? 0);
    }

    // Sort best-selling dishes.
    final sortedBestSellers = bestSellers.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ReportData(
      orderCount: orderCount,
      revenue: revenue,
      averageOrderValue: orderCount == 0 ? 0 : revenue / orderCount,
      estimatedIngredientCost: ingredientCost,
      estimatedGrossProfit: revenue - ingredientCost,
      inventoryValue: inventoryValue,
      lowStockCount: lowStockCount,
      outOfStockCount: outOfStockCount,
      paymentBreakdown: payments,
      bestSellingItems: Map.fromEntries(sortedBestSellers.take(5)),
      dailyRevenue: values,
      dailyLabels: labels,
    );
  }
}
