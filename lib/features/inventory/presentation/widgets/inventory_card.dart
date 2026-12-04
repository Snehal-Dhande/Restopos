import 'package:flutter/material.dart';

import '../../domain/ingredient_model.dart';

class InventoryCard extends StatelessWidget {
  final IngredientModel ingredient;
  final VoidCallback onTap;
  final VoidCallback onStockIn;
  final VoidCallback onStockOut;

  const InventoryCard({
    super.key,
    required this.ingredient,
    required this.onTap,
    required this.onStockIn,
    required this.onStockOut,
  });

  static const green = Color(0xFF176B4D);

  @override
  Widget build(BuildContext context) {
    final Color statusColor = ingredient.isOutOfStock
        ? Colors.red
        : ingredient.isLowStock
        ? Colors.orange.shade800
        : green;
    final String status = ingredient.isOutOfStock
        ? 'Out of stock'
        : ingredient.isLowStock
        ? 'Low stock'
        : 'In stock';

    return Card(
      elevation: 1,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 11),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xFFE7F2EC),
                    child: Icon(_iconFor(ingredient.category), color: green),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ingredient.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ingredient.category,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Row(
                children: [
                  Expanded(
                    child: _metric(
                      'Available',
                      '${_fmt(ingredient.currentQuantity)} ${ingredient.unit}',
                    ),
                  ),
                  Expanded(
                    child: _metric(
                      'Minimum',
                      '${_fmt(ingredient.minimumQuantity)} ${ingredient.unit}',
                    ),
                  ),
                  Expanded(
                    child: _metric(
                      'Unit cost',
                      '₹${_fmt(ingredient.unitCost)}',
                    ),
                  ),
                ],
              ),
              const Divider(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onStockIn,
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Stock In'),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onStockOut,
                      icon: const Icon(Icons.remove, size: 17),
                      label: const Text('Stock Out'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
      const SizedBox(height: 3),
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    ],
  );

  String _fmt(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  IconData _iconFor(String category) {
    switch (category.toLowerCase()) {
      case 'vegetables':
        return Icons.eco_outlined;
      case 'fruits':
        return Icons.apple;
      case 'dairy':
        return Icons.egg_alt_outlined;
      case 'meat':
        return Icons.set_meal_outlined;
      case 'grains':
        return Icons.grain;
      case 'beverages':
        return Icons.local_drink_outlined;
      case 'spices':
        return Icons.spa_outlined;
      default:
        return Icons.inventory_2_outlined;
    }
  }
}
