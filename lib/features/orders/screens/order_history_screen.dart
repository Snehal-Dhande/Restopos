import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../billing/services/invoice_pdf_service.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  late Future<List<OrderModel>> ordersFuture;

  static const Color green = Color(0xFF176B4D);
  static const Color cream = Color(0xFFFFF9F0);

  @override
  void initState() {
    super.initState();
    ordersFuture = OrderRepository.instance.getAllOrders();
  }

  void refreshOrders() {
    setState(() {
      ordersFuture = OrderRepository.instance.getAllOrders();
    });
  }

  Future<void> previewInvoice(OrderModel order) async {
    try {
      await InvoicePdfService.instance.printInvoice(
        order: order,
        paymentMethod: order.paymentMethod ?? 'Not recorded',
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to generate invoice: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> shareInvoice(OrderModel order) async {
    try {
      await InvoicePdfService.instance.shareInvoice(
        order: order,
        paymentMethod: order.paymentMethod ?? 'Not recorded',
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to share invoice: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text(
          'Order History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: cream,
        actions: [
          IconButton(
            onPressed: refreshOrders,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh orders',
          ),
        ],
      ),
      body: FutureBuilder<List<OrderModel>>(
        future: ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: green));
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Unable to load orders: ${snapshot.error}'),
            );
          }

          final orders = snapshot.data ?? [];

          if (orders.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 65,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No orders yet',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Your saved orders will appear here.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];

              return Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ExpansionTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE4F1E9),
                    child: Icon(Icons.receipt_long, color: AppColors.primary),
                  ),
                  title: Text(
                    order.orderNumber,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('${order.orderType} • ${order.orderStatus}'),
                  trailing: Text(
                    '₹${order.total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Date: ${order.createdAt}'),

                          const SizedBox(height: 8),
                          const Divider(),

                          ...order.items.map((item) {
                            final name = item['name'] ?? 'Item';
                            final quantityValue =
                                item['quantity'] ?? item['qty'] ?? 1;
                            final quantity = quantityValue is num
                                ? quantityValue.toInt()
                                : int.tryParse(quantityValue.toString()) ?? 1;
                            final priceValue = item['price'] ?? 0;
                            final price = priceValue is num
                                ? priceValue.toDouble()
                                : double.tryParse(priceValue.toString()) ?? 0;

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text('$name × $quantity')),
                                  Text(
                                    '₹${(price * quantity).toStringAsFixed(2)}',
                                  ),
                                ],
                              ),
                            );
                          }),

                          const Divider(),

                          _amountRow('Subtotal', order.subtotal),
                          _amountRow('GST', order.tax),
                          _amountRow('Total', order.total, bold: true),

                          const SizedBox(height: 10),

                          Row(
                            children: [
                              const Text(
                                'Payment: ',
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                              Text(
                                order.paymentStatus.toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: order.paymentStatus == 'paid'
                                      ? green
                                      : Colors.orange.shade800,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 5),

                          Text(
                            'Payment Method: ${order.paymentMethod ?? 'Not recorded'}',
                          ),

                          const SizedBox(height: 16),

                          // Invoice action buttons.
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    previewInvoice(order);
                                  },
                                  icon: const Icon(Icons.picture_as_pdf),
                                  label: const Text('View / Print'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: green,
                                    side: const BorderSide(color: green),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    shareInvoice(order);
                                  },
                                  icon: const Icon(Icons.share),
                                  label: const Text('Share PDF'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: green,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _amountRow(String label, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 16 : 14,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }
}
