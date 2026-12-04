import 'package:flutter/material.dart';

import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../domain/customer_model.dart';

class CustomerProfileScreen extends StatefulWidget {
  final CustomerModel customer;
  const CustomerProfileScreen({super.key, required this.customer});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);
  late Future<List<OrderModel>> ordersFuture;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  void _loadOrders() {
    final id = widget.customer.id;
    ordersFuture = id == null
        ? Future.value(<OrderModel>[])
        : OrderRepository.instance.getOrdersByCustomer(id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        backgroundColor: cream,
        title: const Text(
          'Customer Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(_loadOrders),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<OrderModel>>(
        future: ordersFuture,
        builder: (context, snapshot) {
          final orders = snapshot.data ?? [];
          final paidOrders = orders
              .where((o) => o.paymentStatus.toLowerCase() == 'paid')
              .toList();
          final spending = paidOrders.fold<double>(
            0,
            (sum, o) => sum + o.total,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 42,
                        backgroundColor: Colors.white,
                        child: Text(
                          widget.customer.name.isEmpty
                              ? '?'
                              : widget.customer.name[0].toUpperCase(),
                          style: const TextStyle(
                            color: green,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        widget.customer.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.customer.phone,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (widget.customer.email?.isNotEmpty == true)
                        Text(
                          widget.customer.email!,
                          style: const TextStyle(color: Colors.white70),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _statCard(
                        'Loyalty Points',
                        '${widget.customer.loyaltyPoints}',
                        Icons.star,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statCard(
                        'Paid Spending',
                        '₹${spending.toStringAsFixed(2)}',
                        Icons.currency_rupee,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _section(
                  'Customer Information',
                  Column(
                    children: [
                      _info('Customer ID', '${widget.customer.id ?? '-'}'),
                      _info('Name', widget.customer.name),
                      _info('Phone', widget.customer.phone),
                      _info('Email', widget.customer.email ?? 'Not provided'),
                      _info('Joined On', widget.customer.createdAt),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _section(
                  'Order History',
                  snapshot.connectionState == ConnectionState.waiting
                      ? const Center(
                          child: CircularProgressIndicator(color: green),
                        )
                      : snapshot.hasError
                      ? Text('Unable to load orders: ${snapshot.error}')
                      : orders.isEmpty
                      ? const Text(
                          'No linked orders yet. Select this customer during checkout for future orders.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        )
                      : Column(
                          children: orders.map((order) {
                            final paid =
                                order.paymentStatus.toLowerCase() == 'paid';
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE4F1E9),
                                child: Icon(Icons.receipt_long, color: green),
                              ),
                              title: Text(
                                order.orderNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${order.orderType} • ${order.orderStatus} • ${order.paymentStatus}',
                              ),
                              trailing: Text(
                                '₹${order.total.toStringAsFixed(2)}',
                                style: TextStyle(
                                  color: paid ? green : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: green, size: 27),
          const SizedBox(height: 9),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: green,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _info(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
