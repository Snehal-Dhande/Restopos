import 'package:flutter/material.dart';

import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../services/invoice_pdf_service.dart';

class PaymentScreen extends StatefulWidget {
  final OrderModel order;

  const PaymentScreen({super.key, required this.order});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);
  static const orange = Color(0xFFEBA34A);

  String selectedMethod = 'Cash';
  bool isProcessing = false;

  final List<Map<String, dynamic>> paymentMethods = [
    {
      'name': 'Cash',
      'icon': Icons.payments_outlined,
      'description': 'Cash payment at counter',
    },
    {
      'name': 'UPI',
      'icon': Icons.qr_code_2,
      'description':
          'QR payment setup required. Real UPI is not connected yet.',
    },
    {
      'name': 'Card',
      'icon': Icons.credit_card,
      'description': 'Debit / Credit card (demo mode)',
    },
  ];

  Future<void> confirmPayment() async {
    if (isProcessing) return;
    if (selectedMethod == 'UPI') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'UPI QR is not configured yet. Add the restaurant UPI ID and connect payment verification before accepting UPI payments.',
          ),
        ),
      );
      return;
    }

    setState(() {
      isProcessing = true;
    });

    try {
      int orderId;

      if (widget.order.id != null) {
        orderId = widget.order.id!;
      } else {
        final unsavedOrder = OrderModel(
          customerId: widget.order.customerId,
          orderNumber: widget.order.orderNumber,
          orderType: widget.order.orderType,
          items: widget.order.items,
          subtotal: widget.order.subtotal,
          tax: widget.order.tax,
          total: widget.order.total,
          paymentMethod: null,
          paymentStatus: 'pending',
          orderStatus: widget.order.orderStatus,
          createdAt: widget.order.createdAt,
        );

        orderId = await OrderRepository.instance.saveOrder(unsavedOrder);
      }

      await OrderRepository.instance.completePayment(
        orderId: orderId,
        paymentMethod: selectedMethod,
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(Icons.check_circle, color: green, size: 60),
            title: const Text(
              'Payment Successful!',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Order ID: ${widget.order.orderNumber}'),
                const SizedBox(height: 8),
                Text('Payment Method: $selectedMethod'),
                const SizedBox(height: 8),
                Text(
                  'Amount: ₹${widget.order.total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: green,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Payment recorded successfully.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  try {
                    await InvoicePdfService.instance.printInvoice(
                      order: widget.order,
                      paymentMethod: selectedMethod,
                    );
                  } catch (error) {
                    if (!mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Could not print invoice: $error'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.print),
                label: const Text('Print Invoice'),
              ),
              TextButton.icon(
                onPressed: () async {
                  try {
                    await InvoicePdfService.instance.shareInvoice(
                      order: widget.order,
                      paymentMethod: selectedMethod,
                    );
                  } catch (error) {
                    if (!mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Could not share invoice: $error'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.share),
                label: const Text('Share Invoice'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Done'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment could not be saved: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text(
          'Payment',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: cream,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Amount to Pay',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '₹${widget.order.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.order.orderNumber,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              const Text(
                'Order Summary',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              ...widget.order.items.map((item) {
                final name = item['name']?.toString() ?? 'Item';
                final quantity =
                    (item['quantity'] as num?)?.toInt() ??
                    (item['qty'] as num?)?.toInt() ??
                    1;
                final price = (item['price'] as num?)?.toDouble() ?? 0;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Expanded(child: Text('$name × $quantity')),
                      Text('₹${(price * quantity).toStringAsFixed(2)}'),
                    ],
                  ),
                );
              }),

              const Divider(height: 25),

              amountRow('Subtotal', widget.order.subtotal),
              amountRow('Tax', widget.order.tax),

              const Divider(height: 25),

              amountRow('Total', widget.order.total, bold: true),

              const SizedBox(height: 28),

              const Text(
                'Select Payment Method',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 14),

              ...paymentMethods.map((method) {
                final name = method['name'] as String;
                final icon = method['icon'] as IconData;
                final description = method['description'] as String;
                final selected = selectedMethod == name;

                return GestureDetector(
                  onTap: isProcessing
                      ? null
                      : () {
                          setState(() {
                            selectedMethod = name;
                          });
                        },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFFE4F1E9) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? green : Colors.black12,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, color: green, size: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                description,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: selected ? green : Colors.grey,
                        ),
                      ],
                    ),
                  ),
                );
              }),

              if (selectedMethod == 'UPI')
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Colors.deepOrange),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          "UPI QR is not configured. A real QR needs GARAVA's verified UPI ID. Payment must be confirmed by a payment provider before the order can be marked Paid.",
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 15),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: (isProcessing || selectedMethod == 'UPI')
                      ? null
                      : confirmPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: isProcessing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Confirm Payment',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 12),

              const Center(
                child: Text(
                  'Cash and Card are recorded in demo mode. No real money is collected.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget amountRow(String label, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 18 : 14,
              color: bold ? green : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
