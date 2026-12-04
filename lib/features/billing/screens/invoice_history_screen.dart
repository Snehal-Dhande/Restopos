import 'package:flutter/material.dart';

import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../services/invoice_pdf_service.dart';

class InvoiceHistoryScreen extends StatefulWidget {
  const InvoiceHistoryScreen({super.key});

  @override
  State<InvoiceHistoryScreen> createState() => _InvoiceHistoryScreenState();
}

class _InvoiceHistoryScreenState extends State<InvoiceHistoryScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);

  final TextEditingController searchController = TextEditingController();

  List<OrderModel> invoices = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    loadInvoices();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadInvoices() async {
    try {
      final orders = await OrderRepository.instance.getAllOrders();

      if (!mounted) return;

      setState(() {
        invoices = orders
            .where((order) => order.paymentStatus.toLowerCase() == 'paid')
            .toList();
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load invoices: $error')),
      );
    }
  }

  List<OrderModel> get filteredInvoices {
    if (searchQuery.trim().isEmpty) return invoices;

    final query = searchQuery.trim().toLowerCase();

    return invoices.where((order) {
      return order.orderNumber.toLowerCase().contains(query) ||
          (order.paymentMethod ?? '').toLowerCase().contains(query) ||
          order.orderType.toLowerCase().contains(query);
    }).toList();
  }

  String formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;

    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');

    return '$day/$month/${local.year}';
  }

  Future<void> printInvoice(OrderModel order) async {
    try {
      await InvoicePdfService.instance.printInvoice(
        order: order,
        paymentMethod: order.paymentMethod ?? 'Not recorded',
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Print failed: $error')));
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

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Share failed: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleInvoices = filteredInvoices;

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text(
          'Invoice History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: cream,
        actions: [
          IconButton(
            onPressed: loadInvoices,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search invoice number, order type...',
                prefixIcon: const Icon(Icons.search, color: green),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: green,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Paid Invoices',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${invoices.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : visibleInvoices.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.receipt_long_outlined,
                          size: 65,
                          color: Colors.grey,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          invoices.isEmpty
                              ? 'No paid invoices yet'
                              : 'No matching invoices found',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: loadInvoices,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: visibleInvoices.length,
                      itemBuilder: (context, index) {
                        final order = visibleInvoices[index];

                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.receipt,
                                      color: green,
                                      size: 27,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        order.orderNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      'PAID',
                                      style: TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 22),
                                Text('Date: ${formatDate(order.createdAt)}'),
                                const SizedBox(height: 5),
                                Text('Order: ${order.orderType}'),
                                const SizedBox(height: 5),
                                Text(
                                  'Payment: ${order.paymentMethod ?? 'Not recorded'}',
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Total Amount',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '₹${order.total.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: () => printInvoice(order),
                                        icon: const Icon(Icons.print),
                                        label: const Text('Print'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () => shareInvoice(order),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: green,
                                          foregroundColor: Colors.white,
                                        ),
                                        icon: const Icon(Icons.share),
                                        label: const Text('Share'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
