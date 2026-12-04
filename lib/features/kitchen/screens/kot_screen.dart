import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';

class KotScreen extends StatefulWidget {
  const KotScreen({super.key});

  @override
  State<KotScreen> createState() => _KotScreenState();
}

class _KotScreenState extends State<KotScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);

  late Future<List<OrderModel>> ordersFuture;

  Timer? _refreshTimer;

  String selectedFilter = 'All';
  bool isUpdating = false;

  final List<String> filters = ['All', 'Pending', 'Preparing', 'Ready'];

  @override
  void initState() {
    super.initState();

    // Load orders immediately when the screen opens.
    ordersFuture = OrderRepository.instance.getKitchenOrders();

    // Automatically refresh kitchen orders every 5 seconds.
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;

      setState(() {
        ordersFuture = OrderRepository.instance.getKitchenOrders();
      });
    });
  }

  @override
  void dispose() {
    // Stop the timer when the screen is closed.
    _refreshTimer?.cancel();
    super.dispose();
  }

  // Manually refresh orders.
  Future<void> refreshOrders() async {
    if (!mounted) return;

    final future = OrderRepository.instance.getKitchenOrders();

    setState(() {
      ordersFuture = future;
    });

    try {
      await future;
    } catch (error) {
      debugPrint('KITCHEN REFRESH ERROR: $error');
    }
  }

  // Update kitchen order status.
  Future<void> changeStatus(OrderModel order, String newStatus) async {
    if (order.id == null || isUpdating) return;

    setState(() {
      isUpdating = true;
    });

    try {
      await OrderRepository.instance.updateOrderStatus(
        orderId: order.id!,
        status: newStatus,
      );

      if (!mounted) return;

      setState(() {
        ordersFuture = OrderRepository.instance.getKitchenOrders();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order ${order.orderNumber} updated to '
            '${newStatus.toUpperCase()}',
          ),
          backgroundColor: green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update order: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isUpdating = false;
        });
      }
    }
  }

  // Filter orders according to selected status.
  List<OrderModel> filterOrders(List<OrderModel> orders) {
    if (selectedFilter == 'All') return orders;

    final status = selectedFilter.toLowerCase();

    return orders.where((order) {
      final current = order.orderStatus.toLowerCase();

      if (status == 'pending') {
        return current == 'placed' || current == 'pending';
      }

      return current == status;
    }).toList();
  }

  // Get status color.
  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'preparing':
        return Colors.orange;
      case 'ready':
        return Colors.blue;
      case 'completed':
        return green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.deepOrange;
    }
  }

  // Convert database status to display status.
  String displayStatus(String status) {
    if (status.toLowerCase() == 'placed') {
      return 'Pending';
    }

    return status[0].toUpperCase() + status.substring(1);
  }

  // Format the order creation time for the kitchen ticket.
  String orderTime(String createdAt) {
    final parsed = DateTime.tryParse(createdAt);
    if (parsed == null) return 'Time unavailable';

    final local = parsed.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  // Get next status.
  String nextStatus(String status) {
    switch (status.toLowerCase()) {
      case 'placed':
      case 'pending':
        return 'preparing';
      case 'preparing':
        return 'ready';
      case 'ready':
        return 'completed';
      default:
        return '';
    }
  }

  // Get next action button label.
  String nextButtonLabel(String status) {
    switch (status.toLowerCase()) {
      case 'placed':
      case 'pending':
        return 'Start Preparing';
      case 'preparing':
        return 'Mark as Ready';
      case 'ready':
        return 'Complete Order';
      default:
        return 'Completed';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        backgroundColor: cream,
        title: const Text(
          'Kitchen Display',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: refreshOrders,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh kitchen orders',
          ),
        ],
      ),
      body: Column(
        children: [
          buildHeader(),
          buildFilters(),
          Expanded(
            child: FutureBuilder<List<OrderModel>>(
              future: ordersFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: green),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 45,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Unable to load kitchen orders:\n${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: refreshOrders,
                            child: const Text('Try Again'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final allOrders = snapshot.data ?? [];
                final visibleOrders = filterOrders(allOrders);

                if (visibleOrders.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: refreshOrders,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 130),
                        Icon(Icons.restaurant, size: 65, color: Colors.grey),
                        SizedBox(height: 12),
                        Center(
                          child: Text(
                            'No kitchen orders',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(height: 5),
                        Center(
                          child: Text(
                            'New active orders will appear here.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: refreshOrders,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 1100
                          ? 3
                          : constraints.maxWidth >= 650
                          ? 2
                          : 1;

                      return GridView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          mainAxisExtent: 310,
                        ),
                        itemCount: visibleOrders.length,
                        itemBuilder: (context, index) {
                          return buildOrderCard(visibleOrders[index]);
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Kitchen header.
  Widget buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: green,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.soup_kitchen, color: Colors.white, size: 36),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kitchen Orders',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage food preparation and order status',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Status filter chips.
  Widget buildFilters() {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: filters.map((filter) {
            final selected = selectedFilter == filter;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(filter),
                selected: selected,
                selectedColor: green,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) {
                  setState(() {
                    selectedFilter = filter;
                  });
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // Individual kitchen order card.
  Widget buildOrderCard(OrderModel order) {
    final status = order.orderStatus.toLowerCase();
    final color = statusColor(status);
    final next = nextStatus(status);

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long, color: green),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.orderNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        orderTime(order.createdAt),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    displayStatus(status),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  order.orderType,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),

            const Divider(height: 22),

            const Text(
              'Order Items',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            Expanded(
              child: ListView(
                children: order.items.map((item) {
                  final name = item['name']?.toString() ?? 'Item';
                  final quantity =
                      (item['quantity'] as num?)?.toInt() ??
                      int.tryParse(item['quantity']?.toString() ?? '') ??
                      0;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '× $quantity',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

            const Divider(height: 18),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Order Total', style: TextStyle(color: Colors.grey)),
                Text(
                  '₹${order.total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: next.isEmpty || isUpdating
                    ? null
                    : () => changeStatus(order, next),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  next.isEmpty ? 'Order Completed' : nextButtonLabel(status),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
