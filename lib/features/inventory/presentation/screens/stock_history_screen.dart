import 'package:flutter/material.dart';

import '../../data/inventory_repository.dart';

class StockHistoryScreen extends StatefulWidget {
  const StockHistoryScreen({super.key});
  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen> {
  late Future<List<Map<String, Object?>>> _history;
  @override
  void initState() {
    super.initState();
    _history = InventoryRepository.instance.getStockHistory();
  }

  void _reload() =>
      setState(() => _history = InventoryRepository.instance.getStockHistory());

  String _date(String? raw) {
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return raw;
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}  ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      appBar: AppBar(
        title: const Text('Stock History'),
        backgroundColor: const Color(0xFFFFF9F0),
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _history,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load history: ${snapshot.error}'),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('No stock transactions yet.'));
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 9),
              itemBuilder: (context, index) {
                final row = rows[index];
                final type = row['transaction_type']?.toString() ?? '';
                final isAdd = type == 'ADD' || type == 'OPENING';
                final quantity = (row['quantity'] as num?)?.toDouble() ?? 0;
                final oldQty =
                    (row['previous_quantity'] as num?)?.toDouble() ?? 0;
                final newQty = (row['new_quantity'] as num?)?.toDouble() ?? 0;
                return Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (isAdd ? Colors.green : Colors.red)
                          .withValues(alpha: .12),
                      child: Icon(
                        isAdd ? Icons.add : Icons.remove,
                        color: isAdd ? Colors.green : Colors.red,
                      ),
                    ),
                    title: Text(
                      row['ingredient_name']?.toString() ?? 'Ingredient',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '$type • ${_date(row['created_at']?.toString())}\n${row['note']?.toString() ?? ''}\n${oldQty.toStringAsFixed(2)} → ${newQty.toStringAsFixed(2)}',
                    ),
                    isThreeLine: true,
                    trailing: Text(
                      '${isAdd ? '+' : '-'}${quantity.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: isAdd ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
